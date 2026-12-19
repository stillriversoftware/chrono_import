# frozen_string_literal: true

module ChronoImport
  module Strategies
    # MagnetoSpeed V3 `LOG.CSV`, from its SD card. Many series in one file,
    # space-padded, with the unit on every shot row. Series numbers restart
    # within a file, so each `Series, n, Shots:` line starts a new string
    # whatever its number. The file holds no dates at all.
    class MagnetoSpeed
      SERIES = /^\s*Series,\s*(\d+)\s*,\s*Shots:/i

      # " 1, 2, 2769, ft/s   "
      SHOT = /\A\s*\d+\s*,\s*\d+\s*,\s*(\d+(?:\.\d+)?)\s*,\s*(\S+)\s*\z/

      def self.format = :magnetospeed_csv

      def self.kind = :text

      def self.detect(raw)
        raw.match?(SERIES)
      end

      def initialize(raw, clock: Clock.new, limits: DEFAULT_LIMITS)
        @raw = raw
        @limits = limits
      end

      def parse
        series = []

        @raw.each_line do |line|
          if (match = line.match(SERIES))
            series << [match[1], []]
          elsif (match = line.match(SHOT)) && series.any?
            shots = series.last[1]
            shots << build_shot(match, shots.length + 1)
            raise LimitExceededError, "Session contains too many shots" if shots.length > @limits.shots_per_session
          end
        end

        series.reject { |_number, shots| shots.empty? }.map do |number, shots|
          ShotString.new(started_at: nil, notes: "MagnetoSpeed series #{number}", shots: shots)
        end
      end

      private

      def build_shot(match, number)
        unit = Speed.unit(match[2]) || raise(ParseError, "Unknown velocity unit: #{match[2]}")

        Shot.new(number: number, **Speed.attributes(match[1].to_f, unit))
      end
    end
  end
end
