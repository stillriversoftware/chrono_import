# frozen_string_literal: true

require "test_helper"

class StatsTest < ChronoImportTest
  test "average, sample standard deviation, and extreme spread" do
    stats = ChronoImport::Stats.new([2843, 2851, 2839, 2847, 2855])

    assert_in_delta 2847.0, stats.average.to_f, 0.001
    assert_in_delta 6.32, stats.std_dev, 0.01
    assert_equal 16, stats.extreme_spread
    assert_equal 2855, stats.high
    assert_equal 2839, stats.low
    assert_equal 5, stats.count
  end

  test "std_dev needs two shots, average and spread need one" do
    one = ChronoImport::Stats.new([2843])
    assert_nil one.std_dev
    assert_equal 2843, one.average
    assert_equal 0, one.extreme_spread

    none = ChronoImport::Stats.new([])
    assert none.empty?
    assert_nil none.average
    assert_nil none.std_dev
    assert_nil none.extreme_spread
  end

  test "small_sample? is under ten shots" do
    assert ChronoImport::Stats.new([2843] * 9).small_sample?
    refute ChronoImport::Stats.new([2843] * 10).small_sample?
    refute ChronoImport::Stats.new([]).small_sample?
  end

  test "parse reads one per line, comma separated, and decimals" do
    assert_equal [2843, 2851, 2839.5], ChronoImport::Stats.parse("2843\n2851, 2839.5\n").velocities.map(&:to_f)
  end

  test "parse ignores shot numbers, fps labels, and blank lines" do
    pasted = <<~TEXT
      Shot  Velocity
      1     2843 fps
      2     2851 fps

      3     2839 fps
    TEXT

    assert_equal [2843, 2851, 2839], ChronoImport::Stats.parse(pasted).velocities.map(&:to_i)
  end

  test "parse strips thousands separators without eating shot-number commas" do
    assert_equal [2843, 2851], ChronoImport::Stats.parse("2,843 2,851").velocities.map(&:to_i)
    assert_equal [2843, 2851], ChronoImport::Stats.parse("1,2843\n2,2851").velocities.map(&:to_i)
    assert_equal [2841, 2842, 2843], ChronoImport::Stats.parse("2841,2842,2843").velocities.map(&:to_i)
  end

  test "parse of junk or nothing is empty" do
    assert ChronoImport::Stats.parse("no numbers here").empty?
    assert ChronoImport::Stats.parse(nil).empty?
    assert ChronoImport::Stats.parse("1 2 3 4").empty?
  end

  test "velocities are BigDecimal whatever numeric type comes in" do
    stats = ChronoImport::Stats.new([2843, 2851.5, "2839.25".to_d])

    assert stats.velocities.all?(BigDecimal)
    assert_kind_of BigDecimal, stats.average
    assert_equal "2844.58".to_d, stats.average.round(2)
  end

  test "std_dev uses the sample divisor, not the population one" do
    # Population SD of these two would be 5.
    assert_in_delta 7.0711, ChronoImport::Stats.new([2840, 2850]).std_dev, 0.0001
  end

  test "identical velocities have no spread" do
    stats = ChronoImport::Stats.new([2843.1] * 5)

    assert_equal 0, stats.std_dev
    assert_equal 0, stats.extreme_spread
  end

  test "parse keeps 100 and drops anything lower or negative" do
    assert_equal [100], ChronoImport::Stats.parse("99.9 100 -2843 .5").velocities.map(&:to_i)
  end

  test "parse returns the class it was called on, so apps can subclass" do
    subclass = Class.new(ChronoImport::Stats)

    assert_instance_of subclass, subclass.parse("2843")
  end

  test "matches the summary a Garmin unit printed for its own string" do
    stats = ChronoImport::Stats.new(parse(File.read(GARMIN_CSV)).strings.first.shots.map(&:velocity_fps))

    assert_in_delta 2490.8, stats.average, 0.1
    assert_in_delta 50.0, stats.extreme_spread, 0.001
    # The unit prints 20.9, the population SD; ours is the sample SD.
    assert_in_delta 20.9, stats.std_dev * Math.sqrt(2.0 / 3), 0.1
  end

  test "matches the summary a LabRadar printed for its own series" do
    stats = ChronoImport::Stats.new(parse(File.read(LABRADAR_CSV)).strings.first.shots.map(&:velocity_fps))

    assert_in_delta 2553.00, stats.average, 0.01
    assert_in_delta 117.79, stats.extreme_spread, 0.001
    assert_in_delta 2597.83, stats.high, 0.001
    assert_in_delta 2480.04, stats.low, 0.001
    assert_in_delta 41.07, stats.std_dev, 0.01
  end
end
