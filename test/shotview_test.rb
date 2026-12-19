# frozen_string_literal: true

require "test_helper"
require "chrono_import/fixtures"

# Real ShotView CSVs with renamed sessions: old and new layouts, English and
# German, fps and m/s. Expected values were read off the files by hand, and the
# average, SD and spread are the ones ShotView wrote in each file.
class ShotviewTest < ChronoImportTest
  Sample = Data.define(:file, :unit, :shots, :first, :average, :sd, :spread, :started_at, :first_at, :notes)

  SAMPLES = [
    ["Shotview_i.csv", :fps, 19, 2808.2, 2794.3, 8.5, 31.7,
      [2024, 4, 6, 13, 36], [13, 41, 26], nil],
    ["Shotview_i_de.csv", :mps, 4, 924.3, 918.6, 3.5, 9.2,
      [2025, 2, 8, 10, 8], [10, 8, 59], nil],
    ["xero-import.csv", :mps, 10, 337.4, 341.0, 3.8, 12.9,
      [2024, 5, 12, 18, 19], [18, 19, 39], "4.9 gr"],
    ["Shotview_a.csv", :mps, 10, 488.3, 474.1, 17.1, 62.8,
      [2024, 7, 2, 17, 8], [17, 9, 22], nil],
    ["Hornady_VMAX_64gr__2024-10-04_18-41-13.csv", :mps, 4, 696.7, 697.7, 2.5, 6.1,
      [2024, 10, 4, 18, 41], [18, 43, 5], nil],
    ["CZ457_2026-07-05_13-30-54.csv", :fps, 9, 1369.8, 1370.6, 18.6, 69.8,
      [2026, 7, 5, 13, 30], [13, 32, 27],
      "Patched on MQT with a 218. Had mag problems and only fired 38 / 40 rounds"],
    ["Tikka_T3_CTR_178gr__2026-09-01_10-44-40.csv", :fps, 20, 2610.3, 2617.8, 16.4, 78.5,
      [2026, 9, 1, 10, 44], [10, 45, 5], "Dialed +1.5Mil up, 0.2Mil left. POA was 2.5mil above POI."],
    ["Phoenix_Indoor_range_2026-05-05_14-45-28.csv", :fps, 31, 1229.1, 1228.0, 41.8, 257.2,
      [2026, 5, 5, 15, 15], [14, 48, 26], "Zero'd the Falke HWS at 36m."],
    ["Phoenix_Indoor_range_2026-05-05_15-14-49.csv", :fps, 32, 1050.4, 1075.4, 17.8, 97.3,
      [2026, 5, 5, 15, 35], [15, 18, 37], "Adjusted the zero for the CCI SV. double check at 50m with bigger POA"]
  ].map { |values| Sample.new(*values) }

  SAMPLES.each do |sample|
    test "reads #{sample.file}" do
      path = ChronoImport::Fixtures.path("garmin-xero-c1/#{sample.file}")
      result = File.open(path, "rb") { |io| parse(io) }
      string = result.strings.first
      velocities = string.shots.map(&:velocity_fps)
      fps = (sample.unit == :mps) ? 1 / 0.3048 : 1

      assert_equal :garmin_shotview_csv, result.format
      assert_equal 1, result.strings.length
      assert_equal File.read(path).scan(/^\d+,/).length, string.shots.length
      assert_equal sample.shots, string.shots.length
      assert_in_delta sample.first * fps, velocities.first, 0.01

      # ShotView writes one decimal place, so allow for that in its units. Its SD
      # divides by n, where ChronoImport::Stats divides by n-1.
      mean = velocities.sum / velocities.length
      sd = Math.sqrt(velocities.sum { |v| (v - mean)**2 } / velocities.length)
      assert_in_delta sample.average, mean / fps, 0.11
      assert_in_delta sample.sd, sd / fps, 0.11
      assert_in_delta sample.spread, (velocities.max - velocities.min) / fps, 0.11

      assert_equal Time.utc(*sample.started_at), string.started_at
      assert_equal Time.utc(*sample.started_at.first(3), *sample.first_at), string.shots.first.recorded_at
      assert string.shots.all?(&:recorded_at)
      sample.notes ? assert_equal(sample.notes, string.notes) : assert_nil(string.notes)
      assert_empty string.shots.filter_map(&:notes)
    end
  end

  test "every ShotView CSV sample is covered" do
    files = ChronoImport::Fixtures.all("garmin-xero-c1").grep(/\.csv\z/).map { |path| File.basename(path) }

    assert_equal files, SAMPLES.map(&:file).sort
  end

  test "the title can say anything" do
    expected = parse(File.read(GARMIN_CSV)).strings

    ['"Date, January 1, 2001"', "Session Note,not a note", '6.5" barrel', '"24" barrel"', '"unclosed',
      "-,,,", "1, 9999.0, , , , , , ,", "Speed (MPS) test", ""].each do |title|
      csv = File.read(GARMIN_CSV).sub(/\A.*$/) { title }

      assert_equal expected, parse(csv).strings, "title: #{title}"
    end
  end

  test "numbers are read with either decimal separator" do
    {"2519.0" => 2519.0, '"2,519.4"' => 2519.4, '"2,519"' => 2519.0, "2519" => 2519.0,
     '"696,7"' => 696.7, '"1.024,5"' => 1024.5}.each do |text, expected|
      assert_equal expected, parse(garmin_csv(["1,#{text},,,,,,,"])).strings.first.shots.first.velocity_fps, text
    end
  end

  test "m/s is converted to fps" do
    csv = garmin_csv(["1, 800.0, , , , , , ,"]).sub("SPEED (FPS)", "SPEED (MPS)")

    assert_equal 2624.67, parse(csv).strings.first.shots.first.velocity_fps
  end

  test "German months are read" do
    %w[Januar Februar März April Mai Juni Juli August September Oktober November Dezember].each.with_index(1) do |month, number|
      ["8. #{month} 2025 um 10:08", "#{month.upcase} 08, 2025 10:08"].each do |date|
        csv = garmin_csv(["1, 2519.0, , , , , , ,"], date: date)

        assert_equal Time.utc(2025, number, 8, 10, 8), parse(csv).strings.first.started_at, date
      end
    end
  end

  test "a date in an unknown language is refused rather than filled in from today" do
    ["12. toukokuuta 2024 at 18.19", "May 2024"].each do |date|
      error = assert_raises(ChronoImport::ParseError) { parse(garmin_csv(["1, 2519.0, , , , , , ,"], date: date)) }
      assert_equal "Could not find session DATE", error.message
    end
  end

  test "an afternoon time keeps its PM after a narrow no-break space" do
    csv = garmin_csv(["1, 2519.0, , , , 1:56:35\u202FPM, , ,"], date: "February 14, 2026 at 1:56\u202FPM")
    string = parse(csv).strings.first

    assert_equal Time.utc(2026, 2, 14, 13, 56), string.started_at
    assert_equal Time.utc(2026, 2, 14, 13, 56, 35), string.shots.first.recorded_at
  end

  test "a header in an unsupported language is unsupported" do
    assert_raises(ChronoImport::UnsupportedFormatError) do
      parse(garmin_csv(["1, 2519.0, , , , , , ,"]).sub("SPEED (FPS)", "VITESSE (MPS)"))
    end
  end
end
