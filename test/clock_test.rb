# frozen_string_literal: true

require "test_helper"

class ClockTest < ChronoImportTest
  def eastern = ChronoImport::Clock.new(FakeEasternZone.new)

  test "defaults to UTC" do
    [ChronoImport::Clock.new, ChronoImport::Clock.new("UTC")].each do |clock|
      time = clock.parse("2026-02-28 15:37")

      assert_equal Time.utc(2026, 2, 28, 15, 37), time
      assert_predicate time, :utc?
    end
  end

  test "reads wall-clock times in the zone, winter and summer" do
    winter = eastern.parse("2026-02-28 15:37")
    summer = eastern.parse("July 4, 2026 1:56:35 PM")

    assert_equal Time.utc(2026, 2, 28, 20, 37), winter
    assert_equal [15, -5 * 3600], [winter.hour, winter.utc_offset]
    assert_equal Time.utc(2026, 7, 4, 17, 56, 35), summer
    assert_equal [13, -4 * 3600], [summer.hour, summer.utc_offset]
  end

  test "unwraps an ActiveSupport-style zone" do
    clock = ChronoImport::Clock.new(FakeRailsZone.new(FakeEasternZone.new))

    assert_equal Time.utc(2026, 2, 28, 20, 37), clock.parse("2026-02-28 15:37")
  end

  test "a time skipped by the spring clock change moves an hour later" do
    time = eastern.parse("2026-03-08 02:30")

    assert_equal Time.utc(2026, 3, 8, 7, 30), time
    assert_equal 3, time.hour
  end

  test "a time repeated by the fall clock change is read as daylight-saving time" do
    assert_equal Time.utc(2026, 11, 1, 5, 30), eastern.parse("2026-11-01 01:30")
  end

  test "an explicit offset in the text wins over the zone" do
    time = eastern.parse("2026-02-28 15:37 +0000")

    assert_equal Time.utc(2026, 2, 28, 15, 37), time
    assert_equal 10, time.hour
  end

  test "keeps fractional seconds" do
    assert_equal Rational(1, 4), ChronoImport::Clock.new.parse("2026-02-28 15:37:01.25").subsec
  end

  test "a date alone is midnight, and a time alone is today in the zone" do
    # 02:00 UTC on March 1 is still February 28 in the east.
    Time.stub :now, Time.utc(2026, 3, 1, 2) do
      assert_equal Time.utc(2026, 2, 28, 5), eastern.parse("2026-02-28")
      assert_equal Time.utc(2026, 2, 28, 20, 37), eastern.parse("15:37")
    end
  end

  test "text with no date or time is nil, and an impossible date raises" do
    assert_nil ChronoImport::Clock.new.parse("")
    assert_nil ChronoImport::Clock.new.parse("???")
    assert_raises(ArgumentError) { ChronoImport::Clock.new.parse("2026-13-45 10:00") }
  end

  test "a zone identifier without tzinfo loaded says what to do" do
    error = assert_raises(ArgumentError) { ChronoImport::Clock.new("America/New_York") }

    assert_match(/load tzinfo/i, error.message)
  end

  test "rejects something that is not a zone" do
    assert_raises(ArgumentError) { ChronoImport::Clock.new(5) }
  end
end
