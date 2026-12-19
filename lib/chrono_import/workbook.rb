# frozen_string_literal: true

require "stringio"
require "zip"

module ChronoImport
  # Reads the text out of an XLSX file: each sheet's name and its rows, as arrays
  # of strings. Just enough for the plain sheets the chronograph apps write. No
  # formulas, dates or formatting.
  class Workbook
    Sheet = Data.define(:name, :rows)

    MAIN_PART = "xl/workbook.xml"

    # Further columns are ignored. The exports use nine.
    MAX_COLUMNS = 26

    # A malformed file could keep these patterns searching for a very long time.
    ELEMENTS = %w[sheet Relationship row c v si t].to_h { |name|
      [name, Regexp.new("<(?:\\w+:)?#{name}(\\s[^>]*?)?(?:/>|>(.*?)</(?:\\w+:)?#{name}>)", Regexp::MULTILINE, timeout: 5)]
    }.freeze

    ENTITIES = {"lt" => "<", "gt" => ">", "amp" => "&", "quot" => '"', "apos" => "'"}.freeze

    # The workbook in these bytes, or nil if they aren't one.
    def self.open(bytes, limits: DEFAULT_LIMITS)
      zip = Zip::File.open_buffer(StringIO.new(bytes))
      new(zip, limits) if zip.find_entry(MAIN_PART)
    rescue Zip::Error
      nil
    end

    def initialize(zip, limits)
      @zip = zip
      @limits = limits
      @expanded_bytes = 0
    end

    def sheets
      @sheets ||= read_sheets
    rescue Zip::Error, Zlib::Error => e
      raise ParseError, "Could not read this spreadsheet (#{e.message})"
    rescue Regexp::TimeoutError
      raise ParseError, "Could not read this spreadsheet"
    end

    private

    def read_sheets
      raise LimitExceededError, "Archive contains too many files" if @zip.size > @limits.archive_entries

      tags = elements(part(MAIN_PART), "sheet")
      raise LimitExceededError, "File contains too many sessions" if tags.length > @limits.sessions

      targets = elements(part("xl/_rels/workbook.xml.rels"), "Relationship")
        .to_h { |attributes, _body| [attributes["Id"], attributes["Target"]] }

      tags.filter_map do |attributes, _body|
        target = targets[attributes["r:id"]]
        next unless target

        path = target.start_with?("/") ? target.delete_prefix("/") : "xl/#{target}"
        Sheet.new(name: attributes["name"].to_s, rows: rows(part(path)))
      end
    end

    def rows(xml)
      elements(xml, "row").map do |_attributes, body|
        elements(body, "c").each_with_object([]) do |(attributes, cell), row|
          # Empty cells are left out of the file, so go by the cell's reference.
          column = column_index(attributes["r"])
          row[column] = cell_text(attributes["t"], cell) if column && column < MAX_COLUMNS
        end
      end
    end

    # "B12" is column 1.
    def column_index(reference)
      letters = reference.to_s[/\A[A-Z]{1,3}/]
      letters && letters.each_char.reduce(0) { |total, letter| total * 26 + letter.ord - 64 } - 1
    end

    def cell_text(type, cell)
      return text(cell) if type == "inlineStr"

      value = elements(cell, "v").first&.last
      return nil unless value

      (type == "s") ? shared_strings[value.to_i] : unescape(value)
    end

    def shared_strings
      @shared_strings ||=
        if @zip.find_entry("xl/sharedStrings.xml")
          elements(part("xl/sharedStrings.xml"), "si").map { |_attributes, body| text(body) }
        else
          []
        end
    end

    # A string can be split into several runs.
    def text(xml) = elements(xml, "t").map { |_attributes, body| unescape(body) }.join

    # Every element with this name, as [attributes, inner XML].
    def elements(xml, name)
      xml.scan(ELEMENTS.fetch(name)).map do |attributes, body|
        [attributes.to_s.scan(/([\w:]+)="([^"]*)"/).to_h { |key, value| [key, unescape(value)] }, body.to_s]
      end
    end

    def unescape(text)
      text.gsub(/&(?:#x(\h+)|#(\d+)|(\w+));/) do |entity|
        if $1 then [$1.hex].pack("U")
        elsif $2 then [$2.to_i].pack("U")
        else ENTITIES.fetch($3, entity)
        end
      end
    end

    def part(path)
      entry = @zip.find_entry(path) || raise(ParseError, "This spreadsheet is incomplete")
      limit = [@limits.entry_bytes, @limits.expanded_bytes - @expanded_bytes].min
      bytes = entry.get_input_stream { |io| io.read(limit + 1) }.to_s
      raise LimitExceededError, "Archive expands beyond the import limit" if bytes.bytesize > limit

      @expanded_bytes += bytes.bytesize
      bytes.dup.force_encoding(Encoding::UTF_8).scrub
    end
  end
end
