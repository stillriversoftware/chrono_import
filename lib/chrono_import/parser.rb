# frozen_string_literal: true

require "digest"
require "stringio"
require "zip"

module ChronoImport
  # Reads an upload within its limits, splits it into documents, and hands each
  # to the strategy that recognizes it.
  #
  # Aggregates (avg, SD, ES) in the source file are ignored: the apps recompute
  # them so editing or deleting a shot keeps the math honest. Downrange
  # velocities and kinetic energy are dropped for the same reason.
  class Parser
    BOM = "\xEF\xBB\xBF".b.freeze

    # Local file header signature every zip starts with.
    ZIP_MAGIC = "PK\x03\x04".b.freeze

    # A LabRadar export holds one `seriesN.csv` per series alongside a
    # `seriesNShots.csv` restatement of the same shots. The pattern deliberately
    # excludes the latter (the digits must be followed by `.csv`) and the
    # `._`-prefixed copies macOS adds when a zip is rebuilt on a Mac.
    SERIES_ENTRY = %r{(?:\A|/)series(\d+)\.csv\z}i

    READ_CHUNK_BYTES = 64 * 1024

    def initialize(source, time_zone: nil, limits: DEFAULT_LIMITS, formats: nil)
      @formats = formats
      @limits = limits
      @clock = Clock.new(time_zone)
      # Hold the input as raw bytes: a zip must not be forced to UTF-8 before we
      # sniff it, or the magic bytes get mangled. Text is normalized per-document
      # in `normalize` instead.
      @bytes = read_upload(source).force_encoding(Encoding::ASCII_8BIT)
    end

    def parse
      strings = []
      total_shots = 0
      format = nil

      documents.each do |kind, document|
        strategy = strategy_for(kind, document)
        raise UnsupportedFormatError, "No chronograph parser matched this file" unless strategy

        format ||= strategy.format
        parsed = strategy.new(document, clock: @clock, limits: @limits).parse
        if strings.length + parsed.length > @limits.sessions
          raise LimitExceededError, "File contains too many sessions"
        end

        total_shots += parsed.sum { |string| string.shots.length }
        raise LimitExceededError, "File contains too many shots" if total_shots > @limits.total_shots

        utc = strategy.respond_to?(:utc_times?) && strategy.utc_times?
        strings.concat(parsed.map { |string| string.with(fingerprint: Fingerprint.of(string, utc: utc)) })
      end

      raise ParseError, "File contained no shot rows" if strings.empty?

      Result.new(format: format, parser_version: VERSION, strings: strings,
        file_sha256: Digest::SHA256.hexdigest(@bytes))
    end

    private

    def strategy_for(kind, document)
      strategy = ChronoImport.strategies.find { |s| s.kind == kind && s.detect(document) }
      strategy if @formats.nil? || @formats.include?(strategy&.format)
    end

    def read_upload(source)
      if source.respond_to?(:read)
        read_bounded(source, @limits.upload_bytes, "File is too large to import")
      else
        bytes = source.to_s
        raise LimitExceededError, "File is too large to import" if bytes.bytesize > @limits.upload_bytes

        bytes.dup
      end
    end

    def read_bounded(io, limit, message)
      buffer = String.new(capacity: [limit, READ_CHUNK_BYTES].min, encoding: Encoding::ASCII_8BIT)

      while (chunk = io.read([READ_CHUNK_BYTES, limit - buffer.bytesize + 1].min))
        buffer << chunk.b
        raise LimitExceededError, message if buffer.bytesize > limit
      end

      buffer
    end

    # [kind, document] pairs. A plain upload is a single :text document, and a
    # LabRadar zip is one per series, ordered by series number so the strings
    # come back in the order they were shot. A FIT file is its
    # messages, and a spreadsheet is one :workbook.
    def documents
      return [[:fit, Fit.new(@bytes).messages]] if Fit.match?(@bytes)
      return [[:text, normalize(@bytes)]] unless zip?

      workbook = Workbook.open(@bytes, limits: @limits)
      return [[:workbook, workbook]] if workbook

      entries = read_zip_entries
      if entries.empty?
        raise UnsupportedFormatError,
          "Zip contained no LabRadar series files (expected series1.csv, series2.csv, ...)"
      end

      entries.sort_by(&:first).map { |_number, text| [:text, text] }
    end

    # `zip?` only checks the leading magic bytes, so anything from a truncated
    # upload to a renamed .docx reaches this point looking like an archive.
    # Rubyzip signals those with Zip::Error, which is translated to ParseError
    # so callers only ever see this gem's errors. Our own errors below aren't
    # Zip::Errors, so they pass through untouched.
    def read_zip_entries
      entries = []
      expanded_bytes = 0
      entry_count = 0

      Zip::InputStream.open(StringIO.new(@bytes)) do |zip|
        while (entry = zip.get_next_entry)
          entry_count += 1
          raise LimitExceededError, "Archive contains too many files" if entry_count > @limits.archive_entries

          match = entry.name.match(SERIES_ENTRY)
          next unless entry.file? && match
          raise LimitExceededError, "Archive contains too many series files" if entries.length >= @limits.documents
          raise LimitExceededError, "A series file is too large to import" if entry.size > @limits.entry_bytes

          remaining_expanded_bytes = @limits.expanded_bytes - expanded_bytes
          raise LimitExceededError, "Archive expands beyond the import limit" if remaining_expanded_bytes <= 0

          entry_limit = [@limits.entry_bytes, remaining_expanded_bytes].min
          limit_message =
            if @limits.entry_bytes <= remaining_expanded_bytes
              "A series file is too large to import"
            else
              "Archive expands beyond the import limit"
            end
          content = read_bounded(zip, entry_limit, limit_message)
          expanded_bytes += content.bytesize

          entries << [match[1].to_i, normalize(content)]
        end
      end

      entries
    rescue Zip::Error => e
      raise ParseError, "Could not read this zip archive (#{e.message})"
    end

    def zip?
      @bytes.start_with?(ZIP_MAGIC)
    end

    # Strip a UTF-8 BOM if present (Garmin Xero exports lead with one), then hand
    # back UTF-8 text. `scrub` replaces any stray bytes that aren't valid UTF-8 so
    # a note typed in another encoding can't blow up the CSV parser. The original
    # LabRadar pads its header lines with NULs, which are dropped.
    def normalize(bytes)
      bin = bytes.dup.force_encoding(Encoding::ASCII_8BIT)
      bin = bin.byteslice(BOM.bytesize..) if bin.start_with?(BOM)
      bin.force_encoding(Encoding::UTF_8).scrub.delete("\0")
    end
  end
end
