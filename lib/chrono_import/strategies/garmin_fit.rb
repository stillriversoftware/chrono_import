# frozen_string_literal: true

module ChronoImport
  module Strategies
    # Garmin Xero C1 Pro `.fit` file, copied from the unit over USB. One session
    # per file. Speeds are in mm/s, and times are exact instants, not wall-clock.
    class GarminFit
      FILE_ID = 0
      SESSION = 387
      SHOT = 388

      SERIAL_NUMBER = 3
      SPEED = 0

      def self.format = :garmin_fit

      def self.kind = :fit

      def self.utc_times? = true

      # A watch or bike computer writes FIT files too, with no shots in them.
      def self.detect(messages)
        messages.any? { |number, _fields| number == SHOT }
      end

      def initialize(messages, clock: Clock.new, limits: DEFAULT_LIMITS)
        @messages = messages
        @clock = clock
        @limits = limits
      end

      def parse
        shots = fields_of(SHOT).select { |fields| fields[SPEED]&.positive? }
        return [] if shots.empty?
        raise LimitExceededError, "Session contains too many shots" if shots.length > @limits.shots_per_session

        started_at = time(fields_of(SESSION).first) || time(shots.first)
        raise ParseError, "Could not find the session's date" unless started_at

        [ShotString.new(
          started_at: started_at,
          shots: shots.map.with_index(1) { |fields, number| build_shot(fields, number) },
          device_id: fields_of(FILE_ID).first&.fetch(SERIAL_NUMBER, nil)&.to_s
        )]
      end

      private

      def fields_of(message)
        @messages.filter_map { |number, fields| fields if number == message }
      end

      def build_shot(fields, number)
        Shot.new(number: number, recorded_at: time(fields), **Speed.attributes(fields[SPEED] / 1000.0, "m/s"))
      end

      def time(fields)
        seconds = fields && fields[Fit::TIMESTAMP]
        seconds && @clock.at(seconds + Fit::EPOCH)
      end
    end
  end
end
