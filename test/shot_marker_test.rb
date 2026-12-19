# frozen_string_literal: true

require "test_helper"
require "chrono_import/fixtures"

class ShotMarkerTest < ChronoImportTest
  # Strings and shots in each file, counted outside this gem, and how many
  # strings carry the device's own averages.
  {"07" => [53, 950, 42], "14" => [61, 927, 37], "19" => [2, 45, 1]}.each do |day, (strings, shots, averaged)|
    test "reads every string of SM_shotslog_Jan_#{day}.csv" do
      raw = File.read(sample(day))
      result = parse(raw)

      assert_equal :shotmarker_csv, result.format
      assert_equal strings, result.strings.length
      assert_equal shots, result.strings.sum { |string| string.shots.length }
      assert_equal [:target], result.strings.map(&:velocity_location).uniq
      assert_equal strings, result.strings.map(&:fingerprint).uniq.length

      # The device averages its record shots only, which is what excluded means.
      blocks = raw.split(/^(?=[A-Z][a-z]{2} \d{1,2} \d{4},)/).drop(1)
      checked = blocks.zip(result.strings).count do |block, string|
        average = block[/^,,,,avg:,(.*)$/, 1]&.split(",")&.at(8)
        next unless average

        counted = string.shots.reject(&:excluded).map(&:original_value)
        assert_in_delta average.to_f, counted.sum / counted.length, 0.11
      end
      assert_equal averaged, checked
    end
  end

  test "a string's date, details and first shot" do
    first, *, last = parse(File.read(sample("07"))).strings
    shot = first.shots.first

    assert_equal "String 1 (16, 600y, 200-14X)", first.notes
    assert_equal Time.utc(2025, 1, 7, 18, 57, 23), first.started_at
    assert_equal Time.utc(2025, 1, 7, 18, 57, 23), shot.recorded_at
    assert_equal [2004.92, 611.1, "m/s"], [shot.velocity_fps, shot.original_value, shot.original_unit]
    assert_equal "String 53 (7, 600y, 200-17X)", last.notes
  end

  test "sighters and hidden shots are kept, but excluded" do
    shots = parse(File.read(sample("19"))).strings.first.shots

    assert_equal 23, shots.count(&:excluded)
    assert_equal ["S1, sighter", "(S1+), hidden/warning-angle"], shots.first(2).map(&:notes)

    record = parse(File.read(sample("07"))).strings.first.shots.reject(&:excluded)
    assert_equal 20, record.length
    assert_equal [nil], record.map(&:notes).uniq
  end

  # Hand-made from here on.
  test "a name with commas, a string with no shots, and a row with no speed" do
    strings = parse(shotmarker("Jan 07 2025,Doe, Jane,3,600y,", [",6:57:23 pm,1,,X,611.1,2005,", ",6:58:00 pm,2,,X,,,"]) +
      "Jan 07 2025,Empty,3,600y,\n\n,time,id,tags,score,v (m/s),v (fps)\n").strings

    assert_equal ["Doe, Jane (3, 600y)"], strings.map(&:notes)
    assert_equal 1, strings.first.shots.length
  end

  test "fps is used when there is no m/s" do
    shot = parse(shotmarker("Jan 07 2025,A,3,600y,", [",6:57:23 pm,1,,X,,2005,"])).strings.first.shots.first

    assert_equal [2005.0, "fps"], [shot.velocity_fps, shot.original_unit]
  end

  test "a file with no shots, or an impossible date, is a ParseError" do
    assert_raises(ChronoImport::ParseError) { parse(shotmarker("Jan 07 2025,A,3,600y,", [])) }
    assert_raises(ChronoImport::ParseError) { parse(shotmarker("Jan 47 2025,A,3,600y,", [",6:57:23 pm,1,,X,611.1,2005,"])) }
  end

  private

  def sample(day) = ChronoImport::Fixtures.path("shotmarker/SM_shotslog_Jan_#{day}.csv")

  def shotmarker(start, rows)
    ["ShotMarker Archived Data (generated Jan 07 2025)", "Exported 1 strings", "", start, "",
      ",time,id,tags,score,v (m/s),v (fps)", *rows, ""].join("\n")
  end
end
