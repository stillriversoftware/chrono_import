# frozen_string_literal: true

require_relative "garmin_xero"

module ChronoImport
  module Strategies
    # Garmin ShotView's Excel export: one sheet per session, laid out like the
    # CSV but with a blank row where the CSV has a "-" separator.
    class GarminXlsx < GarminXero
      HEADER_CELL = /\A(?:speed|tempo) \((fps|mps)\)\z/i

      def self.format = :garmin_shotview_xlsx

      def self.kind = :workbook

      def self.detect(workbook)
        workbook.sheets.any? { |sheet| header_index(sheet.rows) }
      end

      def self.header_index(rows)
        rows.index { |row| row[0].to_s.strip == "#" && row[1].to_s.strip.match?(HEADER_CELL) }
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

        @unit = Speed.unit(sheet.rows[index][1][HEADER_CELL, 1])
        shot_rows, metadata_rows = sheet.rows.drop(index + 1).partition { |row| row[0].to_s.strip.match?(/\A\d+\z/) }
        return nil if shot_rows.empty?
        raise LimitExceededError, "Session contains too many shots" if shot_rows.length > @limits.shots_per_session

        build_string(metadata_rows, shot_rows)
      end

      # The spreadsheet writes an empty session note as "0.0".
      def session_note(rows)
        note = super
        note unless note == "0.0"
      end
    end
  end
end
