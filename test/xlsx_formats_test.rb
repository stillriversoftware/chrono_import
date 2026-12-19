# frozen_string_literal: true

require "test_helper"
require "chrono_import/fixtures"

# ShotView's and Athlon's Excel exports, checked against the summary each app
# wrote in every sheet.
class XlsxFormatsTest < ChronoImportTest
  SUMMARY = {
    average: ["AVERAGE SPEED", "Average velocity"],
    sd: ["STD DEV", "STANDARDABWEICHUNG", "Standard deviation"],
    spread: ["SPREAD", "STREUUNG", "Extreme spread"]
  }.freeze

  {
    "garmin-xero-c1/Shotview_i.xlsx" => [:garmin_shotview_xlsx, "fps", [77, 20, 40, 5, 5, 5, 5, 25, 39, 1, 3, 3, 3, 5]],
    "garmin-xero-c1/Shotview_i_de.xlsx" => [:garmin_shotview_xlsx, "m/s", [5, 5]],
    "athlon-rangecraft/rangecraft_de.xlsx" => [:athlon_rangecraft_xlsx, "m/s", [3, 3, 3, 9, 3, 9, 17]]
  }.each do |file, (format, unit, counts)|
    test "reads #{file}" do
      bytes = sample(file)
      result = parse(bytes)
      sheets = ChronoImport::Workbook.open(bytes).sheets

      assert_equal format, result.format
      assert_equal counts, result.strings.map { |string| string.shots.length }
      assert_equal counts.length, result.strings.map(&:fingerprint).uniq.length

      result.strings.zip(sheets) do |string, sheet|
        speeds = string.shots.map(&:original_value)
        mean = speeds.sum / speeds.length
        # Both apps divide by n, where ChronoImport::Stats divides by n-1.
        sd = Math.sqrt(speeds.sum { |speed| (speed - mean)**2 } / speeds.length)

        assert_in_delta summary(sheet, :average), mean, 0.11, sheet.name
        assert_in_delta summary(sheet, :sd), sd, 0.11, sheet.name
        assert_in_delta summary(sheet, :spread), speeds.max - speeds.min, 0.11, sheet.name
        assert_equal [unit], string.shots.map(&:original_unit).uniq
        assert string.shots.all?(&:recorded_at)
        assert_nil string.notes
      end
    end
  end

  test "ShotView dates and times" do
    english = parse(sample("garmin-xero-c1/Shotview_i.xlsx")).strings.first
    german = parse(sample("garmin-xero-c1/Shotview_i_de.xlsx")).strings.first

    assert_equal [Time.utc(2024, 4, 6, 13, 52), Time.utc(2024, 4, 6, 13, 57, 11)], [english.started_at, english.shots.first.recorded_at]
    assert_equal [Time.utc(2025, 2, 8, 10, 26), Time.utc(2025, 2, 8, 10, 26, 39)], [german.started_at, german.shots.first.recorded_at]
    assert_equal [3143.04, 958.0], [german.shots.first.velocity_fps, german.shots.first.original_value]
  end

  test "Athlon dates come from the sheet names" do
    strings = parse(sample("athlon-rangecraft/rangecraft_de.xlsx")).strings

    assert_equal [Time.utc(2025, 11, 8, 9, 21, 25), Time.utc(2026, 2, 13, 14, 6, 30)], [strings.first, strings.last].map(&:started_at)
    assert_equal Time.utc(2025, 11, 8, 9, 25), strings.first.shots.first.recorded_at
  end

  # Hand-made from here on.
  SHOTVIEW_HEADER = ["#", "Speed (FPS)", "Δ AVG (FPS)", "KE (FT-LB)", "Power Factor", "Time", "Clean Bore", "Cold Bore", "Shot Notes"].freeze
  ATHLON_HEADER = ["SHOT #", "SPEED (FPS)", "DEV/AVG (FPS)", "KE", "POWER FACTOR", "TIME", "CLEAN BORE", "COLD BORE", "SHOT NOTES"].freeze
  SHOT = ["1", "2519.0", nil, nil, nil, "1:56:35 PM", "yes", nil, "flyer"].freeze

  test "the same ShotView string has one fingerprint as CSV and as XLSX" do
    rows = [["Any title"], SHOTVIEW_HEADER, SHOT, [], ["SESSION NOTE", "41.5gr"], ["DATE", "February 14, 2026 at 1:56 PM"]]
    xlsx = parse(xlsx_with("One" => rows)).strings.first
    csv = parse(garmin_csv(["1, 2519.0, , , , 1:56:35 PM, yes, , flyer"], note: "41.5gr")).strings.first

    assert_equal csv, xlsx
  end

  test "sheets with no shots and sheets that aren't sessions are skipped" do
    date = ["DATE", "February 14, 2026 at 1:56 PM"]
    bytes = xlsx_with("Notes" => [["hello"]], "Empty" => [["t"], SHOTVIEW_HEADER, date], "One" => [["t"], SHOTVIEW_HEADER, SHOT, date])

    assert_equal 1, parse(bytes).strings.length
    assert_raises(ChronoImport::ParseError) { parse(xlsx_with("Empty" => [["t"], SHOTVIEW_HEADER, date])) }
    assert_raises(ChronoImport::ParseError) { parse(xlsx_with("No date" => [["t"], SHOTVIEW_HEADER, SHOT])) }
  end

  test "Athlon notes, flags and fps" do
    rows = [["Session notes", "41.5gr"], ATHLON_HEADER, SHOT]
    string = parse(xlsx_with("260214135600123" => rows)).strings.first
    shot = string.shots.first

    assert_equal [Time.utc(2026, 2, 14, 13, 56), "41.5gr"], [string.started_at, string.notes]
    assert_equal [2519.0, "fps", true, nil, "flyer"], [shot.velocity_fps, shot.original_unit, shot.clean_bore, shot.cold_bore, shot.notes]
  end

  test "an Athlon sheet whose name isn't a date is a ParseError" do
    ["Sheet1", "261314135600123"].each do |name|
      error = assert_raises(ChronoImport::ParseError) { parse(xlsx_with(name => [ATHLON_HEADER, SHOT])) }
      assert_match(/could not determine the date of sheet #{name}/i, error.message)
    end
  end

  private

  def sample(file) = File.binread(ChronoImport::Fixtures.path(file))

  def summary(sheet, name)
    sheet.rows.find { |row| SUMMARY.fetch(name).include?(row.first) }[1].to_f
  end
end
