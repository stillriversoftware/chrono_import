# frozen_string_literal: true

require "test_helper"
require "chrono_import/fixtures"

class GarminFitTest < ChronoImportTest
  # Read with a separate decoder. The minimum, maximum and average are the ones
  # in each file's session message, in mm/s.
  {
    "06-18-2024_15-47-11" => [10, 265_391, [253_934, 289_885, 270_937], [2024, 6, 18, 13, 47, 11], [2024, 6, 18, 13, 48, 1], "3479405784"],
    "06-18-2024_15-50-06" => [15, 286_795, [261_130, 318_522, 287_959], [2024, 6, 18, 13, 50, 6], [2024, 6, 18, 13, 53, 35], "3479405784"],
    "06-18-2024_15-56-35" => [22, 384_820, [333_297, 394_264, 370_190], [2024, 6, 18, 13, 56, 35], [2024, 6, 18, 13, 58, 29], "3479405784"],
    "08-10-2026_10-44-31" => [5, 980_278, [974_340, 980_506, 977_623], [2026, 8, 10, 8, 44, 31], [2026, 8, 10, 8, 48, 39], "3486871502"]
  }.each do |name, (count, first, (min, max, average), started_at, first_at, device)|
    test "reads #{name}.fit" do
      result = parse(sample(name))
      string = result.strings.first
      speeds = string.shots.map { |shot| (shot.original_value * 1000).round }

      assert_equal :garmin_fit, result.format
      assert_equal 1, result.strings.length
      assert_equal (1..count).to_a, string.shots.map(&:number)
      assert_equal [first, min, max], [speeds.first, speeds.min, speeds.max]
      assert_in_delta average, speeds.sum.fdiv(count), 1
      assert_equal ["m/s"], string.shots.map(&:original_unit).uniq
      assert_in_delta first / 304.8, string.shots.first.velocity_fps, 0.006
      assert_equal Time.utc(*started_at), string.started_at
      assert_equal Time.utc(*first_at), string.shots.first.recorded_at
      assert_equal device, string.device_id
    end
  end

  test "times are exact instants, so the zone changes how they read and not when they are" do
    utc = parse(sample("08-10-2026_10-44-31")).strings.first
    eastern = parse(sample("08-10-2026_10-44-31"), time_zone: FakeEasternZone.new).strings.first

    assert_equal utc.started_at, eastern.started_at
    refute_equal utc.started_at.hour, eastern.started_at.hour
    assert_equal utc.fingerprint, eastern.fingerprint
  end

  test "an incomplete file is an error" do
    bytes = sample("08-10-2026_10-44-31")

    [12, 14, 60, 200, bytes.bytesize - 3].each do |length|
      assert_raises(ChronoImport::ParseError, "#{length} bytes") { parse(bytes.byteslice(0, length)) }
    end
  end

  test "a FIT file with no shots in it is unsupported" do
    definition = [0x40, 0, 0, 0, 1, 4, 4, 0x86].pack("CCCS<CCCC")
    data = definition + [0, 1_155_285_871].pack("CL<")
    activity = [14, 16, 21_147, data.bytesize].pack("CCS<L<") + ".FIT" + "\0\0" + data + "\0\0"

    assert_raises(ChronoImport::UnsupportedFormatError) { parse(activity) }
  end

  test "the per-session shot limit applies" do
    assert_raises(ChronoImport::LimitExceededError) do
      parse(sample("06-18-2024_15-47-11"), limits: limits(shots_per_session: 9))
    end
  end

  private

  def sample(name) = File.binread(ChronoImport::Fixtures.path("garmin-xero-c1/#{name}.fit"))
end
