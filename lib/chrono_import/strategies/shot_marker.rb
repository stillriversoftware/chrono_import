# frozen_string_literal: true

module ChronoImport
  module Strategies
    # ShotMarker electronic target `SM_shotslog` export. Many strings per file.
    # Each starts with `Jan 07 2025,<name>,<target>,600y,200-14X`, then a header
    # row, the shots, and `avg:` and `SD:` rows that have no time.
    #
    # Speeds are measured at the target, not the muzzle. Only plainly numbered
    # shots count in the file's own averages: sighters ("S1") and hidden shots
    # ("(S1+)") don't, so they come back as excluded.
    class ShotMarker
      # The name can hold commas, so the other fields are taken from the end.
      STRING_START = /\A([A-Z][a-z]{2} \d{1,2} \d{4}),(.*),([^,]*),([^,]*),([^,]*)\z/
      RECORD_SHOT = /\A\d+\z/

      def self.format = :shotmarker_csv

      def self.kind = :text

      def self.detect(raw)
        raw.match?(/\AShotMarker Archived Data/i)
      end

      def initialize(raw, clock: Clock.new, limits: DEFAULT_LIMITS)
        @raw = raw
        @clock = clock
        @limits = limits
      end

      def parse
        string = nil
        strings = []

        @raw.each_line do |line|
          line = line.strip
          if (match = line.match(STRING_START))
            string = {date: match[1], notes: build_notes(match), shots: []}
            strings << string
          elsif string && line.start_with?(",")
            read_row(string, line.split(",").map(&:strip))
          end
        end

        strings.reject { |found| found[:shots].empty? }.map { |found| build_string(found) }
      end

      private

      def build_notes(match)
        details = [match[3], match[4], match[5]].map(&:strip).reject(&:empty?).join(", ")
        "#{match[2].strip} (#{details})".strip
      end

      def read_row(string, cells)
        if cells.include?("v (m/s)")
          string[:columns] = cells.each_with_index.to_h
        elsif string[:columns]
          shot = build_shot(string, cells)
          return unless shot

          string[:shots] << shot
          raise LimitExceededError, "Session contains too many shots" if string[:shots].length > @limits.shots_per_session
        end
      end

      # nil for a row that isn't a shot with a speed.
      def build_shot(string, cells)
        time, id, tags, meters, feet = ["time", "id", "tags", "v (m/s)", "v (fps)"].map { |name| cells[string[:columns][name] || cells.length].to_s }
        return nil if time.empty?

        # The m/s column is the finer of the two: one decimal, where fps is whole.
        speed = meters.to_f.positive? ? [meters.to_f, "m/s"] : [feet.to_f, "fps"]
        return nil unless speed.first.positive?

        excluded = !id.match?(RECORD_SHOT)
        Shot.new(
          number: string[:shots].length + 1,
          recorded_at: parse_time(string[:date], time),
          notes: Text.presence([(id if excluded), Text.presence(tags)].compact.join(", ")),
          excluded: excluded,
          **Speed.attributes(*speed)
        )
      end

      def build_string(found)
        started_at = found[:shots].first.recorded_at
        raise ParseError, "Could not determine the date of #{found[:notes]}" unless started_at

        ShotString.new(started_at: started_at, notes: found[:notes], shots: found[:shots], velocity_location: :target)
      end

      def parse_time(date, time)
        @clock.parse("#{date} #{time}")
      rescue ArgumentError
        nil
      end
    end
  end
end
