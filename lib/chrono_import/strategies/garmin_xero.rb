# frozen_string_literal: true

require "csv"

module ChronoImport
  module Strategies
    # Garmin Xero / Xero C1 format. Identified by the "session started" title
    # row and the "SPEED (FPS)" header. Shot rows run until a blank separator.
    # One file holds one string.
    class GarminXero
      METADATA_LABELS = ["date", "session note"].freeze

      def self.format = :garmin_shotview_csv

      def self.detect(raw)
        raw.match?(/session started at/i) && raw.match?(/SPEED \(FPS\)/i)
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
          notes: metadata(metadata_rows, "session note"),
          shots: shot_rows.map.with_index(1) { |row, number| build_shot(row, number, started_at) }
        )]
      end

      private

      def read_rows
        metadata_rows = []
        shot_rows = []
        header_found = false
        reading_shots = false

        each_row do |row|
          unless header_found
            metadata_rows << row if metadata_row?(row)
            header_found = row.compact.any? { |cell| cell.to_s.include?("SPEED (FPS)") }
            reading_shots = header_found
            next
          end

          # Separator is `-,,,,,,`: first column is "-" and the rest are blank.
          if row.first&.strip == "-"
            reading_shots = false
            next
          end
          unless reading_shots
            metadata_rows << row if metadata_row?(row)
            next
          end
          next unless row[0].to_s.strip.match?(/\A\d+\z/) # must start with a shot number

          shot_rows << row
          raise LimitExceededError, "Session contains too many shots" if shot_rows.length > @limits.shots_per_session
        end

        raise ParseError, "Could not find shot data header" unless header_found
        raise ParseError, "CSV contained no shot rows" if shot_rows.empty?

        [metadata_rows, shot_rows]
      end

      # Garmin CSVs have `, "text"` (space before the opening quote) which the
      # strict CSV parser rejects. `liberal_parsing` tolerates it. Any remaining
      # low-level CSV failure is promoted to ParseError.
      def each_row(&)
        CSV.parse(@raw, liberal_parsing: true, &)
      rescue CSV::MalformedCSVError => e
        raise ParseError, "Malformed CSV (#{e.message})"
      end

      def build_shot(row, number, started_at)
        Shot.new(
          number: number,
          velocity_fps: row[1].to_s.strip.to_f,
          recorded_at: parse_time(row[5].to_s.strip, started_at),
          clean_bore: parse_bool(row[6]),
          cold_bore: parse_bool(row[7]),
          notes: Text.presence(row[8].to_s.strip)
        )
      end

      def metadata_row?(row)
        METADATA_LABELS.include?(row.first.to_s.strip.downcase)
      end

      def metadata(rows, label)
        row = rows.find { |r| r.first.to_s.strip.casecmp?(label) }
        row && Text.presence(row[1].to_s.strip)
      end

      # Garmin DATE row: `DATE, "February 14, 2026 at 1:56 PM",,,,,`. The space
      # before the quote stops the CSV parser treating it as a quoted field, so
      # the value arrives split at its own comma and has to be put back together.
      def parse_date(rows)
        row = rows.find { |r| r.first.to_s.strip.casecmp?("date") }
        return nil unless row

        raw = row.drop(1).join(",").delete('"').sub(/[,\s]+\z/, "").strip
        @clock.parse(raw.sub(" at ", " "))
      rescue ArgumentError
        nil
      end

      # Each shot's TIME column is a time-of-day like "1:56:35 PM". Combine
      # with the session date so we get a full timestamp.
      def parse_time(raw, started_at)
        return nil if Text.blank?(raw)

        @clock.parse("#{started_at.strftime("%Y-%m-%d")} #{raw}")
      rescue ArgumentError
        nil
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
