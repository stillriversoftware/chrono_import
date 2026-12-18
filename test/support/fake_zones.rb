# frozen_string_literal: true

# This gem doesn't depend on tzinfo, so these stand in for a TZInfo::Timezone
# and an ActiveSupport::TimeZone. HandloaderPro's wrapper tests cover the real
# ones. Only the error class is defined, never TZInfo::Timezone, so tests still
# see tzinfo as not loaded.
module TZInfo
  class PeriodNotFound < StandardError; end
end

# US Eastern, 2026 only: daylight-saving time runs from March 8 to November 1.
class FakeEasternZone
  Period = Data.define(:observed_utc_offset)
  EST = Period.new(-5 * 3600)
  EDT = Period.new(-4 * 3600)

  def period_for_utc(time)
    (time >= Time.utc(2026, 3, 8, 7) && time < Time.utc(2026, 11, 1, 6)) ? EDT : EST
  end

  def period_for_local(time, dst = nil)
    raise PeriodNotFound if time >= Time.utc(2026, 3, 8, 2) && time < Time.utc(2026, 3, 8, 3)

    if time >= Time.utc(2026, 11, 1, 1) && time < Time.utc(2026, 11, 1, 2)
      return dst ? EDT : yield([EDT, EST])
    end
    (time >= Time.utc(2026, 3, 8, 3) && time < Time.utc(2026, 11, 1, 1)) ? EDT : EST
  end

  PeriodNotFound = TZInfo::PeriodNotFound
end

FakeRailsZone = Data.define(:tzinfo)
