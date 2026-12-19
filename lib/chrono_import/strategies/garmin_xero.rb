# frozen_string_literal: true

require "csv"
require "date"

module ChronoImport
  module Strategies
    # Garmin Xero C1 exports from the ShotView app, in English or German, in
    # fps or m/s. Identified by the header row alone: the title above it is
    # whatever the shooter named the session. Shot rows run until a "-"
    # separator. One file holds one string.
    class GarminXero
      # Older exports write the header in capitals. Newer ones use title case
      # and put a BOM before the "#".
      HEADER = /^\uFEFF?"?#"?,[ \t]*"?(?:speed|tempo) \((fps|mps)\)/i

      DATE_LABELS = %w[date datum].freeze
      NOTE_LABELS = ["session note", "trainingsnotiz"].freeze

      # The German month names Ruby's date parser can't read.
      GERMAN_MONTHS = {"märz" => "March", "mai" => "May", "oktober" => "October", "dezember" => "December"}.freeze

      METERS_PER_FOOT = 0.3048

      def self.format = :garmin_shotview_csv

      def self.detect(raw)
        raw.match?(HEADER)
      end

      def initialize(raw, clock: Clock.new, limits: DEFAULT_LIMITS)
        @raw = raw
        @clock = clock
        @limits = limits
      end

      def parse
        metadata_rows, shot_rows = read_rows

        started_at = parse_date(metadata_rows)
        raise ParseError, "Could not find session DATE" unless started_at

        [ShotString.new(
          started_at: started_at,
          notes: session_note(metadata_rows),
          shots: shot_rows.map.with_index(1) { |row, number| build_shot(row, number, started_at) }
        )]
      end

      private

      def read_rows
        header = @raw.match(HEADER)
        raise ParseError, "Could not find shot data header" unless header

        @metric = header[1].casecmp?("mps")
        metadata_rows = []
        shot_rows = []
        reading_shots = true

        # Start at the header, so a title can't be mistaken for data.
        each_row(@raw[header.begin(0)..]) do |row|
          # Separator is `-,,,,,,`: first column is "-" and the rest are blank.
          if row.first&.strip == "-"
            reading_shots = false
            next
          end
          unless reading_shots
            metadata_rows << row
            next
          end
          next unless row[0].to_s.strip.match?(/\A\d+\z/) # must start with a shot number

          shot_rows << row
          raise LimitExceededError, "Session contains too many shots" if shot_rows.length > @limits.shots_per_session
        end

        raise ParseError, "CSV contained no shot rows" if shot_rows.empty?

        [metadata_rows, shot_rows]
      end

      # Garmin CSVs have `, "text"` (space before the opening quote) which the
      # strict CSV parser rejects. `liberal_parsing` tolerates it. Any remaining
      # low-level CSV failure is promoted to ParseError.
      def each_row(csv, &)
        CSV.parse(csv, liberal_parsing: true, &)
      rescue CSV::MalformedCSVError => e
        raise ParseError, "Malformed CSV (#{e.message})"
      end

      def build_shot(row, number, started_at)
        Shot.new(
          number: number,
          velocity_fps: parse_velocity(row[1].to_s),
          recorded_at: parse_time(row[5].to_s.strip, started_at),
          clean_bore: parse_bool(row[6]),
          cold_bore: parse_bool(row[7]),
          notes: parse_note(row[8])
        )
      end

      def parse_velocity(text)
        speed = parse_number(text)
        @metric ? (speed / METERS_PER_FOOT).round(2) : speed
      end

      # Reads "2519.0", "1,369.8" and the German "696,7" and "1.024,5". The last
      # separator is the decimal one, unless the number is only comma-grouped
      # thousands ("2,519"): ShotView writes one decimal place, never three.
      def parse_number(text)
        digits = text.gsub(/[[:space:]]/, "")
        return digits.delete(",").to_f if digits.match?(/\A\d{1,3}(?:,\d{3})+\z/)

        whole, separator, fraction = digits.rpartition(/[.,]/)
        separator.empty? ? digits.to_f : "#{whole.delete(".,")}.#{fraction}".to_f
      end

      # Older exports write an empty note as ` "" `, which the CSV parser leaves
      # as text because of the space before the quote.
      def parse_note(text)
        note = text.to_s.strip
        note = note[1..-2] if note.length > 1 && note.start_with?('"') && note.end_with?('"')
        Text.presence(note)
      end

      def metadata_row(rows, labels)
        rows.find { |row| labels.include?(row.first.to_s.strip.downcase) }
      end

      def session_note(rows)
        row = metadata_row(rows, NOTE_LABELS)
        row && parse_note(row[1])
      end

      # Garmin DATE row: `DATE, "February 14, 2026 at 1:56 PM",,,,,`. The space
      # before the quote stops the CSV parser treating it as a quoted field, so
      # the value arrives split at its own comma and has to be put back together.
      # Newer exports write `Date,"JULY 05, 2026 13:30"`, and German ones
      # `DATUM, "8. Februar 2025 um 10:08"`.
      def parse_date(rows)
        row = metadata_row(rows, DATE_LABELS)
        return nil unless row

        raw = row.drop(1).join(",").delete('"').sub(/[,\s]+\z/, "").strip
        text = clean_time(raw.gsub(/[[:space:]]+/, " ").sub(/ (?:at|um) /i, " "))
        text = text.gsub(/[[:alpha:]]+/) { |word| GERMAN_MONTHS.fetch(word.downcase, word) }

        # The clock fills in missing parts from today, so a date it can only
        # half read would be silently wrong.
        return nil unless %i[year mon mday].all? { |part| Date._parse(text, false).key?(part) }

        @clock.parse(text)
      rescue ArgumentError
        nil
      end

      # Each shot's TIME column is a time-of-day like "1:56:35 PM". Combine
      # with the session date so we get a full timestamp.
      def parse_time(raw, started_at)
        return nil if Text.blank?(raw)

        @clock.parse("#{started_at.strftime("%Y-%m-%d")} #{clean_time(raw)}")
      rescue ArgumentError
        nil
      end

      # Some locales separate the time with dots, as in "18.19.39", and some put
      # a narrow no-break space before AM or PM.
      def clean_time(text)
        text.gsub(/[[:space:]]+/, " ").sub(/(?<![\d.])(\d{1,2})\.(\d{2})(?:\.(\d{2}))?(?= ?[AP]M\z|\z)/i) do
          [$1, $2, $3].compact.join(":")
        end
      end

      def parse_bool(value)
        cleaned = value.to_s.strip
        return nil if cleaned.empty?

        %w[true 1 y yes x].include?(cleaned.downcase)
      end
    end
  end

  register(Strategies::GarminXero)
end
