# frozen_string_literal: true

module ChronoImport
  module Strategies
    # Autotrickler Two-Box Chrono: one speed in fps per line and nothing else,
    # so it's recognized by every line being a believable speed. Registered last
    # because that's so little to go on. No dates, and no breaks between strings.
    class TwoBox
      LINE = /\A\d{3,4}(?:\.\d+)?\z/
      PLAUSIBLE_FPS = 200..6000

      def self.format = :two_box_csv

      def self.kind = :text

      def self.detect(raw)
        lines = speeds(raw)
        lines.length > 1 && lines.all? { |line| line.match?(LINE) && PLAUSIBLE_FPS.cover?(line.to_f) }
      end

      def self.speeds(raw) = raw.lines.map(&:strip).reject(&:empty?)

      def initialize(raw, clock: Clock.new, limits: DEFAULT_LIMITS)
        @raw = raw
        @limits = limits
      end

      def parse
        speeds = self.class.speeds(@raw)
        raise LimitExceededError, "Session contains too many shots" if speeds.length > @limits.shots_per_session

        shots = speeds.map.with_index(1) { |speed, number| Shot.new(number: number, **Speed.attributes(speed.to_f, "fps")) }
        [ShotString.new(started_at: nil, shots: shots)]
      end
    end
  end
end
