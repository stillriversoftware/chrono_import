# frozen_string_literal: true

require "csv"

module ChronoImport
  module Strategies
    # LabRadar LX format - one CSV per series, semicolon-delimited, led by a
    # `sep=;` hint for Excel. A metadata block (device, series number, shooting
    # conditions, the unit's own stats) precedes a `Shot ID` table.
    #
    # Only V0 - the muzzle velocity - is imported. The downrange V/Ke columns are
    # named for the distances the unit was configured with (V20.33, V47.00, ...),
    # so they move between exports; columns are located by header name rather than
    # position for that reason. A 0 in a velocity column means the radar got no
    # return at that distance, so shots with no muzzle reading are skipped rather
    # than imported as 0 fps.
    class LabRadarLx
      METADATA_LABELS = [
        "notes", "device id", "series no", "temperature", "humidity",
        "station pressure", "wind speed", "wind dir.", "units velocity", "stats - average"
      ].freeze

      # The unit's spelling => ours.
      UNITS = {"degf" => "°F", "degc" => "°C", "deg" => "°"}.freeze

      def self.format = :labradar_series_csv

      def self.kind = :text

      def self.detect(raw)
        raw.match?(/^Shot ID;\s*V0;/i)
      end

      def initialize(raw, clock: Clock.new, limits: DEFAULT_LIMITS)
        @raw = raw
        @clock = clock
        @limits = limits
      end

      def parse
        metadata_rows, shots, header_found = parse_rows
        raise ParseError, "Could not find shot data header" unless header_found

        # A LabRadar can export an armed-but-unfired series: header, no rows.
        # Yield nothing for those rather than failing the whole archive - the
        # importer errors only if no series anywhere had shots.
        return [] if shots.empty?

        started_at = shots.first.recorded_at
        unless started_at
          raise ParseError, "Could not determine the date of series #{series_number(metadata_rows)}"
        end

        [ShotString.new(
          started_at: started_at,
          notes: build_notes(metadata_rows),
          shots: shots,
          device_id: metadata(metadata_rows, "Device ID"),
          conditions: build_conditions(metadata_rows)
        )]
      end

      private

      def parse_rows
        # Drop the Excel `sep=;` hint - it isn't data, and it would otherwise
        # read as a stray one-column row.
        text = @raw.sub(/\A\s*sep=.*\r?\n/i, "")
        metadata_rows = []
        shots = []
        columns = nil
        source_shot_count = 0

        CSV.parse(text, col_sep: ";", liberal_parsing: true) do |row|
          unless columns
            metadata_rows << row if metadata_row?(row)
            columns = column_indexes(row) if row&.first.to_s.strip.casecmp?("shot id")
            next
          end

          break unless row[0].to_s.strip.match?(/\A\d+\z/)

          source_shot_count += 1
          if source_shot_count > @limits.shots_per_session
            raise LimitExceededError, "Session contains too many shots"
          end

          velocity = row[columns[:velocity]].to_s.strip.tr(",", ".").to_f
          next unless velocity.positive?

          shots << Shot.new(
            number: shots.length + 1,
            recorded_at: parse_recorded_at(row, columns),
            **Speed.attributes(velocity, velocity_unit(metadata_rows))
          )
        end

        [metadata_rows, shots, !columns.nil?]
      rescue CSV::MalformedCSVError => e
        raise ParseError, "Malformed CSV (#{e.message})"
      end

      def metadata_row?(row)
        METADATA_LABELS.include?(row&.first.to_s.strip.downcase)
      end

      # Locate columns by header name - the downrange columns vary in number and
      # naming with the unit's distance settings, so Date/Time shift position
      # between exports.
      def column_indexes(header)
        cleaned = header.map { |cell| cell.to_s.strip }
        indexes = {
          velocity: cleaned.index { |c| c.casecmp?("v0") },
          date: cleaned.index { |c| c.casecmp?("date") },
          time: cleaned.index { |c| c.casecmp?("time") }
        }
        raise ParseError, "Shot table has no V0 column" unless indexes[:velocity]

        indexes
      end

      # Date and Time are separate columns ("2026-02-28" and "15:37"). The unit
      # records to the minute, so several shots in a string share a timestamp.
      def parse_recorded_at(row, columns)
        date = columns[:date] && row[columns[:date]].to_s.strip
        time = columns[:time] && row[columns[:time]].to_s.strip
        return nil if Text.blank?(date)

        @clock.parse([parse_date(date), time].reject { |part| Text.blank?(part) }.join(" "))
      rescue ArgumentError
        nil
      end

      # Already in an order the clock reads. The V1 differs.
      def parse_date(text) = text

      # The shot table doesn't name its unit, but the lines above it do.
      def velocity_unit(rows)
        unit = metadata(rows, "Units velocity") || metadata(rows, "Stats - Average", 2)
        return "fps" unless unit

        Speed.unit(unit) || raise(ParseError, "Unknown velocity unit: #{unit}")
      end

      def build_notes(rows)
        device = metadata(rows, "Device ID")

        [
          metadata(rows, "Notes"),
          "LabRadar series #{series_number(rows)}#{" (#{device})" if device}"
        ].compact.join("\n")
      end

      def build_conditions(rows)
        conditions = Conditions.new(
          temperature: measurement(rows, "Temperature"),
          humidity: measurement(rows, "Humidity"),
          pressure: measurement(rows, "Station Pressure"),
          wind_speed: measurement(rows, "Wind Speed"),
          wind_direction: measurement(rows, "Wind Dir.")
        )
        conditions unless conditions.empty?
      end

      # A condition the shooter actually captured. The unit writes 0 for every
      # field it has no reading for, so 0 means "absent", not "zero".
      def measurement(rows, label)
        value = metadata(rows, label).to_s.tr(",", ".").to_f
        return nil if value.zero?

        unit = metadata(rows, label, 2)
        Measurement.new(value: value, unit: UNITS.fetch(unit.to_s.downcase, unit))
      end

      def series_number(rows)
        metadata(rows, "Series No") || "?"
      end

      # Metadata rows are `Label;value;unit;`.
      def metadata(rows, label, index = 1)
        row = rows.find { |r| r&.first.to_s.strip.casecmp?(label) }
        row && Text.presence(row[index].to_s.strip)
      end
    end
  end
end
