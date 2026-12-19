# frozen_string_literal: true

require "date"

module ChronoImport
  # Reads the wall-clock times in an export as Times in the shooter's zone.
  #
  # Follows ActiveSupport's Time.zone.parse, which this code used before it
  # left Rails: missing date parts come from today, an ambiguous time (clocks
  # going back) is read as daylight-saving time, and a time that never
  # happened (clocks going forward) moves an hour later.
  class Clock
    # time_zone: an ActiveSupport::TimeZone, a TZInfo::Timezone, an identifier
    # such as "America/New_York" (only when tzinfo is already loaded), or nil
    # for UTC.
    def initialize(time_zone = nil)
      @zone = resolve(time_zone)
    end

    # Returns nil when the text holds no date or time at all. Raises
    # ArgumentError when it holds an impossible one.
    def parse(text)
      parts = Date._parse(text, false)
      return nil if parts.empty?
      return in_zone(Time.at(parts[:seconds] + parts.fetch(:sec_fraction, 0))) if parts[:seconds]

      time = build(parts)
      parts[:offset] ? in_zone(time) : from_wall_clock(time)
    end

    # An exact instant, in seconds since the Unix epoch, shown in the zone.
    def at(seconds) = in_zone(Time.at(seconds))

    private

    def resolve(time_zone)
      case time_zone
      when nil, "UTC" then nil
      when String then lookup(time_zone)
      else
        # ActiveSupport::TimeZone wraps the TZInfo zone we need.
        zone = time_zone.respond_to?(:tzinfo) ? time_zone.tzinfo : time_zone
        return zone if zone.respond_to?(:period_for_local)

        raise ArgumentError, "Unsupported time_zone: #{time_zone.inspect}"
      end
    end

    def lookup(identifier)
      unless defined?(::TZInfo::Timezone)
        raise ArgumentError, "Load tzinfo to use a time zone identifier (#{identifier.inspect})"
      end

      begin
        ::TZInfo::Timezone.get(identifier)
      rescue ::TZInfo::InvalidTimezoneIdentifier
        raise ArgumentError, "Unknown time zone: #{identifier.inspect}"
      end
    end

    def build(parts)
      now = in_zone(Time.now)
      Time.new(
        parts.fetch(:year) { now.year },
        parts.fetch(:mon) { now.month },
        parts.fetch(:mday) { (parts[:year] || parts[:mon]) ? 1 : now.day },
        parts.fetch(:hour, 0),
        parts.fetch(:min, 0),
        parts.fetch(:sec, 0) + parts.fetch(:sec_fraction, 0),
        parts.fetch(:offset, 0)
      )
    end

    def in_zone(time)
      return time.getutc unless @zone

      time.getlocal(@zone.period_for_utc(time.getutc).observed_utc_offset)
    end

    # `wall` carries the right digits but is labeled UTC; relabel it.
    def from_wall_clock(wall)
      return wall.getutc unless @zone

      begin
        offset = @zone.period_for_local(wall, true, &:last).observed_utc_offset
      rescue ::TZInfo::PeriodNotFound
        wall += 3600
        retry
      end
      (wall - offset).getlocal(offset)
    end
  end
end
