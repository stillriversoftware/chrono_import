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
        "station pressure", "wind speed", "wind dir."
      ].freeze

      def self.format = :labradar_series_csv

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

        [ShotString.new(started_at: started_at, notes: build_notes(metadata_rows), shots: shots)]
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
            velocity_fps: velocity,
            recorded_at: parse_recorded_at(row, columns)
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

        @clock.parse([date, time].reject { |part| Text.blank?(part) }.join(" "))
      rescue ArgumentError
        nil
      end

      # There is nowhere structured to put shooting conditions yet, so whatever
      # the shooter actually recorded is summarized into the notes. Values left at 0
      # (the LabRadar default when no weather meter is paired) are omitted, which
      # in practice means most imports add just the series/device line.
      def build_notes(rows)
        lines = []
        lines << metadata(rows, "Notes")

        device = metadata(rows, "Device ID")
        lines << "LabRadar series #{series_number(rows)}#{" (#{device})" if device}"

        lines << build_conditions(rows)
        lines.compact.join("\n")
      end

      def build_conditions(rows)
        temperature = recorded(rows, "Temperature")
        humidity = recorded(rows, "Humidity")
        pressure = recorded(rows, "Station Pressure")

        parts = []
        parts << "#{number(temperature)}#{degrees(metadata(rows, "Temperature", 2))}" if temperature
        parts << "#{number(humidity)}% humidity" if humidity
        parts << "#{number(pressure)} #{metadata(rows, "Station Pressure", 2)}" if pressure
        parts << build_wind(rows)

        Text.presence(parts.compact.join(", "))
      end

      def build_wind(rows)
        speed = recorded(rows, "Wind Speed")
        return nil unless speed

        wind = "wind #{number(speed)} #{metadata(rows, "Wind Speed", 2)}".strip
        direction = recorded(rows, "Wind Dir.")
        wind += " @ #{number(direction)}°" if direction
        wind
      end

      # A conditions value the shooter actually captured. The unit writes 0 for
      # every field it has no reading for, so 0 means "absent", not "zero".
      def recorded(rows, label)
        value = metadata(rows, label)
        return nil if value.nil? || value.to_f.zero?

        value
      end

      def degrees(unit)
        case unit.to_s.downcase
        when "degf" then "°F"
        when "degc" then "°C"
        else " #{unit}".rstrip
        end
      end

      def series_number(rows)
        metadata(rows, "Series No") || "?"
      end

      # Metadata rows are `Label;value;unit;`.
      def metadata(rows, label, index = 1)
        row = rows.find { |r| r&.first.to_s.strip.casecmp?(label) }
        row && Text.presence(row[index].to_s.strip)
      end

      # Trim the trailing zeros the unit writes on whole numbers ("62.00" -> "62")
      # so the notes line reads like something a person would type.
      def number(value)
        float = value.to_s.tr(",", ".").to_f
        (float % 1).zero? ? float.to_i.to_s : float.to_s
      end
    end
  end

  register(Strategies::LabRadarLx)
end
