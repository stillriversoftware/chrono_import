# frozen_string_literal: true

require "test_helper"
require "chrono_import/fixtures"

class LabRadarV1Test < ChronoImportTest
  # Expected values are from the files: shots, first and last speed and time,
  # and the unit's own average, SD and spread.
  {
    "SR0003" => [23, 2755, 2755, [19, 12, 31], [19, 29, 30], 2756.21, 6.78, 32.44],
    "SR0004" => [29, 2743, 2483, [19, 49, 28], [20, 16, 29], 2594.14, 111.55, 324.37]
  }.each do |series, (count, first, last, first_at, last_at, average, sd, spread)|
    test "reads #{series} Report.csv" do
      result = parse(File.binread(sample("#{series} Report.csv")))
      string = result.strings.first
      stats = ChronoImport::Stats.new(string.shots.map(&:velocity_fps))

      assert_equal :labradar_v1_csv, result.format
      assert_equal (1..count).to_a, string.shots.map(&:number)
      assert_equal [first, last], [string.shots.first, string.shots.last].map(&:velocity_fps)
      assert_equal Time.utc(2019, 6, 24, *first_at), string.started_at
      assert_equal Time.utc(2019, 6, 24, *first_at), string.shots.first.recorded_at
      assert_equal Time.utc(2019, 6, 24, *last_at), string.shots.last.recorded_at
      assert_equal "LBR-0028391", string.device_id
      assert_equal "LabRadar series #{series.delete("SR")} (LBR-0028391)", string.notes
      assert_nil string.conditions

      # The table holds whole numbers, but the unit's stats use decimals.
      assert_in_delta average, stats.average, 0.6
      assert_in_delta sd, stats.std_dev, 0.6
      assert_in_delta spread, stats.extreme_spread, 1
    end
  end

  # Hand-made from here on.
  test "a gap left by a deleted shot is closed" do
    csv = File.binread(sample("SR0003 Report.csv")).sub(/^0002;.*\n/, "")
    shots = parse(csv).strings.first.shots

    assert_equal (1..22).to_a, shots.map(&:number)
    assert_equal [2755, 2754], shots.first(2).map(&:velocity_fps)
  end

  test "m/s reports are converted" do
    csv = File.binread(sample("SR0003 Report.csv")).sub("Units velocity;fps", "Units velocity;m/s").sub("0001;2755;", "0001;840;")
    shot = parse(csv).strings.first.shots.first

    assert_equal [2755.91, 840.0, "m/s"], [shot.velocity_fps, shot.original_value, shot.original_unit]
  end

  test "an unknown unit is refused rather than guessed" do
    csv = File.binread(sample("SR0003 Report.csv")).sub("Units velocity;fps", "Units velocity;knots")

    assert_match(/unknown velocity unit: knots/i, assert_raises(ChronoImport::ParseError) { parse(csv) }.message)
  end

  test "an impossible date is refused" do
    csv = File.binread(sample("SR0003 Report.csv")).gsub("06-24-2019", "24-06-2019")

    assert_match(/could not determine the date/i, assert_raises(ChronoImport::ParseError) { parse(csv) }.message)
  end

  test "an LX series in m/s is converted too" do
    csv = labradar_csv([LABRADAR_SHOT.sub("2500.00", "762.00")]).sub("Stats - Average;2553.00;fps", "Stats - Average;762.00;m/s")

    assert_equal 2500.0, parse(csv).strings.first.shots.first.velocity_fps
  end

  private

  def sample(name) = ChronoImport::Fixtures.path("labradar-v1/#{name}")
end
