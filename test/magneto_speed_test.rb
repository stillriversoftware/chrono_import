# frozen_string_literal: true

require "test_helper"
require "chrono_import/fixtures"

class MagnetoSpeedTest < ChronoImportTest
  SERIES = /^Series,\s*(\d+), Shots:,\s*(\d+)\s*\r\nMin,(\d+), Max,(\d+)\s*\r\nAvg,(\d+) ,S-D, *([\d.]+)\s*\r\nES ,\s*(\d+)/

  test "every series matches the summary the unit wrote for it" do
    {"LOG.CSV" => 51, "20190624.CSV" => nil}.each do |file, count|
      raw = File.binread(sample(file))
      summaries = raw.scan(SERIES)
      result = parse(raw)

      assert_equal :magnetospeed_csv, result.format
      assert_equal count, summaries.length if count
      assert_equal summaries.length, result.strings.length

      result.strings.zip(summaries) do |string, (number, shots, min, max, average, sd, spread)|
        velocities = string.shots.map(&:velocity_fps)
        stats = ChronoImport::Stats.new(velocities)

        assert_equal "MagnetoSpeed series #{number}", string.notes
        assert_equal (1..shots.to_i).to_a, string.shots.map(&:number)
        assert_equal [min.to_f, max.to_f, spread.to_f], [stats.low, stats.high, stats.extreme_spread].map(&:to_f)
        assert_in_delta average.to_f, stats.average, 1
        # The unit works these out before rounding each speed to a whole number.
        assert_in_delta sd.to_f, stats.std_dev || 0, (sd.include?(".") ? 0.5 : 1)
      end
    end
  end

  test "strings have no date, because the file has none" do
    strings = parse(File.binread(sample("LOG.CSV"))).strings

    assert_equal [nil], strings.map(&:started_at).uniq
    assert_equal [nil], strings.flat_map(&:shots).map(&:recorded_at).uniq
    assert_equal strings.length, strings.map(&:fingerprint).uniq.length
  end

  test "series numbers that restart still make separate strings" do
    numbers = parse(File.binread(sample("LOG.CSV"))).strings.map { |string| string.notes[/\d+/].to_i }

    assert_equal [*1..33, *1..18], numbers
  end

  # Hand-made from here on.
  test "m/s, an empty series and an unknown unit" do
    strings = parse("Series, 1, Shots:, 0\r\nSeries, 2, Shots:, 1\r\n 2, 1, 830, m/s  \r\n").strings
    shot = strings.first.shots.first

    assert_equal ["MagnetoSpeed series 2"], strings.map(&:notes)
    assert_equal [2723.1, 830.0, "m/s"], [shot.velocity_fps, shot.original_value, shot.original_unit]

    error = assert_raises(ChronoImport::ParseError) { parse("Series, 1, Shots:, 1\n 1, 1, 830, knots\n") }
    assert_match(/unknown velocity unit/i, error.message)
    assert_raises(ChronoImport::ParseError) { parse("Series, 1, Shots:, 0\n") }
  end

  test "the per-session shot limit applies" do
    assert_raises(ChronoImport::LimitExceededError) do
      parse(File.binread(sample("LOG.CSV")), limits: limits(shots_per_session: 9))
    end
  end

  private

  def sample(name) = ChronoImport::Fixtures.path("magnetospeed/#{name}")
end
