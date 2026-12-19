# frozen_string_literal: true

module ChronoImport
  module Strategies
    # Athlon Rangecraft Velocity Pro, the Athlon Ballistics app's Excel export.
    # One sheet per session: a ballistic profile that's mostly empty, a summary,
    # then the shots. The date is only in the sheet's name, yyMMddHHmmssSSS.
    class AthlonRangecraft
      HEADER_CELL = /\ASPEED \((FPS|MPS)\)\z/i
      SHEET_NAME = /\A(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})\d{3}\z/

      def self.format = :athlon_rangecraft_xlsx

      def self.kind = :workbook

      def self.detect(workbook)
        workbook.sheets.any? { |sheet| header_index(sheet.rows) }
      end

      def self.header_index(rows)
        rows.index { |row| row[0].to_s.strip.casecmp?("shot #") && row[1].to_s.strip.match?(HEADER_CELL) }
      end

      def initialize(workbook, clock: Clock.new, limits: DEFAULT_LIMITS)
        @workbook = workbook
        @clock = clock
        @limits = limits
      end

      def parse
        @workbook.sheets.filter_map { |sheet| parse_sheet(sheet) }
      end

      private

      # nil for a sheet with no shots, or one that isn't a session.
      def parse_sheet(sheet)
        index = self.class.header_index(sheet.rows)
        return nil unless index

        unit = Speed.unit(sheet.rows[index][1].strip[HEADER_CELL, 1])
        shot_rows = sheet.rows.drop(index + 1).select { |row| row[0].to_s.strip.match?(/\A\d+\z/) }
        return nil if shot_rows.empty?
        raise LimitExceededError, "Session contains too many shots" if shot_rows.length > @limits.shots_per_session

        started_at = parse_sheet_name(sheet.name)
        ShotString.new(
          started_at: started_at,
          notes: session_notes(sheet.rows.first(index)),
          shots: shot_rows.map.with_index(1) { |row, number| build_shot(row, number, unit, started_at) }
        )
      end

      def parse_sheet_name(name)
        year, *rest = name.strip.match(SHEET_NAME)&.captures
        raise ParseError, "Could not determine the date of sheet #{name}" unless year

        month, day, hour, minute, second = rest
        @clock.parse("20#{year}-#{month}-#{day} #{hour}:#{minute}:#{second}")
      rescue ArgumentError
        raise ParseError, "Could not determine the date of sheet #{name}"
      end

      def session_notes(rows)
        row = rows.find { |cells| cells[0].to_s.strip.casecmp?("session notes") }
        row && Text.presence(row[1].to_s.strip)
      end

      def build_shot(row, number, unit, started_at)
        Shot.new(
          number: number,
          recorded_at: parse_time(row[5], started_at),
          clean_bore: flag(row[6]),
          cold_bore: flag(row[7]),
          notes: Text.presence(row[8].to_s.strip),
          **Speed.attributes(row[1].to_s.tr(",", ".").to_f, unit)
        )
      end

      # "9:25 AM", to the minute.
      def parse_time(text, started_at)
        return nil if Text.blank?(text)

        @clock.parse("#{started_at.strftime("%Y-%m-%d")} #{text.gsub(/[[:space:]]+/, " ")}")
      rescue ArgumentError
        nil
      end

      def flag(text)
        return nil if Text.blank?(text)

        %w[true 1 y yes x].include?(text.strip.downcase)
      end
    end
  end
end
