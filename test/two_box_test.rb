# frozen_string_literal: true

require "test_helper"
require "chrono_import/fixtures"

class TwoBoxTest < ChronoImportTest
  test "reads one undated string of every speed in the file" do
    raw = File.binread(ChronoImport::Fixtures.path("twobox-chrono/20190624.csv"))
    result = parse(raw)
    string = result.strings.first

    assert_equal :two_box_csv, result.format
    assert_equal 1, result.strings.length
    assert_equal 75, string.shots.length
    assert_equal raw.split.map(&:to_f), string.shots.map(&:velocity_fps)
    assert_equal (1..75).to_a, string.shots.map(&:number)
    assert_nil string.started_at
    assert_nil string.notes
  end

  # Hand-made from here on.
  test "anything but a plain list of speeds is unsupported" do
    ["2519\n", "2519\nabc\n", "2519,2520\n2521,2522\n", "1\n2\n3\n", "20190624\n20190625\n", "-2519\n2520\n", "9999\n9998\n"].each do |text|
      assert_raises(ChronoImport::UnsupportedFormatError, text.inspect) { parse(text) }
    end
  end

  test "blank lines, decimals and Windows line endings are fine" do
    assert_equal [2519.5, 2520.0], parse("2519.5\r\n\r\n2520\r\n").strings.first.shots.map(&:velocity_fps)
  end

  test "the per-session shot limit applies" do
    assert_raises(ChronoImport::LimitExceededError) { parse("2519\n" * 3, limits: limits(shots_per_session: 2)) }
  end
end
