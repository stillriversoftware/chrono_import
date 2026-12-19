# frozen_string_literal: true

require "test_helper"

# The public contract of ChronoImport.parse, and edge cases beyond the suite
# that came from HandloaderPro.
class ParseTest < ChronoImportTest
  test "reports the format and parser version" do
    garmin = parse(File.read(GARMIN_CSV))
    assert_equal :garmin_shotview_csv, garmin.format
    assert_equal ChronoImport::VERSION, garmin.parser_version

    assert_equal :labradar_series_csv, parse(File.read(LABRADAR_CSV)).format
    assert_equal :labradar_series_csv, parse(File.binread(LABRADAR_MULTI_ZIP)).format
  end

  test "returns immutable value objects" do
    result = parse(File.read(GARMIN_CSV))

    assert_instance_of ChronoImport::Result, result
    assert_instance_of ChronoImport::ShotString, result.strings.first
    assert_instance_of ChronoImport::Shot, result.strings.first.shots.first
    assert_predicate result, :frozen?
  end

  test "accepts a filename" do
    assert_equal 1, parse(File.read(LABRADAR_CSV), filename: "series5.csv").strings.length
  end

  test "both formats read their times in the given zone" do
    zone = FakeEasternZone.new
    garmin = parse(File.read(GARMIN_CSV), time_zone: zone).strings.first
    labradar = parse(File.read(LABRADAR_CSV), time_zone: zone).strings.first

    assert_equal Time.utc(2026, 2, 14, 18, 56), garmin.started_at
    assert_equal [Time.utc(2026, 2, 14, 18, 56, 35), Time.utc(2026, 2, 14, 18, 56, 59), Time.utc(2026, 2, 14, 18, 57, 29)],
      garmin.shots.map(&:recorded_at)
    assert_equal Time.utc(2026, 2, 28, 20, 37), labradar.started_at
    assert_equal Time.utc(2026, 2, 28, 20, 39), labradar.shots.last.recorded_at
  end

  test "an evening string keeps its local date for every shot" do
    # 9 PM Eastern is already the next day in UTC.
    csv = garmin_csv(["1, 2519.0, 0, 0, 0, 9:01:10 PM, , ,"], date: "February 14, 2026 at 9:00 PM")
    shot = parse(csv, time_zone: FakeEasternZone.new).strings.first.shots.first

    assert_equal Time.utc(2026, 2, 15, 2, 1, 10), shot.recorded_at
  end

  test "does not change the caller's string or its encoding" do
    source = File.read(GARMIN_CSV, encoding: "UTF-8").freeze
    copy = source.dup

    parse(source)

    assert_equal copy, source
    assert_equal Encoding::UTF_8, source.encoding
  end

  test "bytes that are not UTF-8 do not break parsing" do
    csv = labradar_csv([LABRADAR_SHOT], notes: "caf\xE9".b.force_encoding("UTF-8"))

    assert_equal "caf\uFFFD", parse(csv).strings.first.notes.lines.first.chomp
  end

  test "empty input is unsupported" do
    ["", StringIO.new(""), nil].each do |source|
      assert_raises(ChronoImport::UnsupportedFormatError) { parse(source) }
    end
  end

  test "a limit failure is a ParseError, and every failure is a ChronoImport::Error" do
    assert_operator ChronoImport::LimitExceededError, :<, ChronoImport::ParseError
    assert_operator ChronoImport::ParseError, :<, ChronoImport::Error
    assert_operator ChronoImport::UnsupportedFormatError, :<, ChronoImport::Error
    refute_operator ChronoImport::UnsupportedFormatError, :<, ChronoImport::ParseError
  end

  test "the corrupt zip fixture is a ParseError" do
    assert_raises(ChronoImport::ParseError) { parse(File.binread(LABRADAR_CORRUPT_ZIP)) }
  end

  # --- Garmin ---

  test "Garmin bore flags and notes" do
    shot = ->(row) { parse(garmin_csv([row])).strings.first.shots.first }

    flagged = shot.call("1, 2519.0, 0, 0, 0, 1:56:35 PM, Yes, x, flyer")
    assert_equal [true, true, "flyer"], [flagged.clean_bore, flagged.cold_bore, flagged.notes]

    cleared = shot.call("1, 2519.0, 0, 0, 0, 1:56:35 PM, no, 0,")
    assert_equal [false, false, nil], [cleared.clean_bore, cleared.cold_bore, cleared.notes]

    unset = shot.call("1, 2519.0, 0, 0, 0, 1:56:35 PM, , ,")
    assert_equal [nil, nil, nil], [unset.clean_bore, unset.cold_bore, unset.notes]
  end

  test "a note of only a non-breaking space is no note" do
    assert_nil parse(garmin_csv(["1, 2519.0, , , , , , ,"], note: "\u00A0")).strings.first.notes
  end

  test "Garmin session note is kept" do
    assert_equal "41.5gr Varget", parse(garmin_csv(["1, 2519.0, , , , , , ,"], note: "41.5gr Varget")).strings.first.notes
  end

  test "Garmin shots are renumbered when the file has gaps, and junk rows are skipped" do
    string = parse(garmin_csv(["3, 2519.0, , , , , , ,", "x, 1.0, , , , , , ,", "7, 2469.0, , , , , , ,"])).strings.first

    assert_equal [1, 2], string.shots.map(&:number)
    assert_equal [2519.0, 2469.0], string.shots.map(&:velocity_fps)
  end

  test "a missing or unreadable Garmin shot time leaves recorded_at nil" do
    times = ["", "25:99:00 PM"].map do |time|
      parse(garmin_csv(["1, 2519.0, , , , #{time}, , ,"])).strings.first.shots.first.recorded_at
    end

    assert_equal [nil, nil], times
  end

  test "a Garmin file with no date, an unreadable one, or no shots is a ParseError" do
    shot = "1, 2519.0, , , , , , ,"

    [garmin_csv([shot], date: nil), garmin_csv([shot], date: "someday")].each do |csv|
      error = assert_raises(ChronoImport::ParseError) { parse(csv) }
      assert_equal "Could not find session DATE", error.message
    end

    error = assert_raises(ChronoImport::ParseError) { parse(garmin_csv([])) }
    assert_equal "CSV contained no shot rows", error.message
  end

  test "a Garmin string keeps the year and time in the file, whatever today is" do
    csv = garmin_csv(["1, 2519.0, 0, 0, 0, 1:56:35 PM, , ,"], date: "December 31, 2024 at 1:56 PM")

    Time.stub :now, Time.utc(2031, 6, 1) do
      string = parse(csv).strings.first

      assert_equal Time.utc(2024, 12, 31, 13, 56), string.started_at
      assert_equal Time.utc(2024, 12, 31, 13, 56, 35), string.shots.first.recorded_at
    end
  end

  test "the Garmin date is read however the row is quoted or padded" do
    csv = garmin_csv(["1, 2519.0, , , , , , ,"])
    row = %(DATE, "February 14, 2026 at 1:56 PM",,,,,)
    assert_includes csv, row

    [
      %(DATE,"February 14, 2026 at 1:56 PM",,,,,),
      %(DATE, "February 14, 2026 at 1:56 PM"),
      %(DATE, February 14, 2026 at 1:56 PM, , ,),
      %(DATE, "14 February 2026 at 13:56",,,,,)
    ].each do |variant|
      assert_equal Time.utc(2026, 2, 14, 13, 56), parse(csv.sub(row, variant)).strings.first.started_at, variant
    end
  end

  # --- LabRadar ---

  test "LabRadar shots have no bore flags or notes" do
    shot = parse(labradar_csv([LABRADAR_SHOT])).strings.first.shots.first

    assert_equal [nil, nil, nil], [shot.clean_bore, shot.cold_bore, shot.notes]
  end

  test "LabRadar decimal commas" do
    shot = parse(labradar_csv(["0001;2500,25;2450;2900;2800;370;9.72;2026-02-28;15:37;"])).strings.first.shots.first

    assert_in_delta 2500.25, shot.velocity_fps, 0.001
  end

  test "LabRadar Windows line endings" do
    string = parse(labradar_csv([LABRADAR_SHOT, LABRADAR_SHOT]).gsub("\n", "\r\n")).strings.first

    assert_equal 2, string.shots.length
    assert_equal "LabRadar series 007 (LBR0001)", string.notes
  end

  test "LabRadar conditions: Celsius, decimals, an unknown unit, and wind with no direction" do
    conditions = lambda do |csv|
      parse(csv).strings.first.conditions.to_h.compact.transform_values { |measurement| [measurement.value, measurement.unit] }
    end

    celsius = labradar_csv([LABRADAR_SHOT], temperature: "16.50", wind_speed: "4,5").sub("degF", "degC")
    assert_equal({temperature: [16.5, "°C"], wind_speed: [4.5, "mph"]}, conditions.call(celsius))

    kelvin = labradar_csv([LABRADAR_SHOT], temperature: "290").sub("degF", "K")
    assert_equal({temperature: [290.0, "K"]}, conditions.call(kelvin))
  end

  test "a LabRadar series with no usable date is a ParseError naming the series" do
    ["", "nope"].each do |date|
      csv = labradar_csv(["0001;2500.00;2450.00;2900.00;2800.00;370.00;9.72;#{date};;"])
      error = assert_raises(ChronoImport::ParseError) { parse(csv) }
      assert_equal "Could not determine the date of series 007", error.message
    end
  end

  # --- Zips ---

  test "a zip sorts series by number, not by name or position" do
    zip = zip_with(%w[10 2 1].to_h { |n| ["series#{n}.csv", labradar_csv([LABRADAR_SHOT], series: n)] })

    assert_equal %w[1 2 10], parse(zip).strings.map { |s| s.notes[/series (\d+)/, 1] }
  end

  test "a zip finds series in folders and any case, and skips macOS and Shots copies" do
    csv = labradar_csv([LABRADAR_SHOT])
    zip = zip_with(
      "export/SERIES1.CSV" => csv,
      "__MACOSX/export/._series1.csv" => "junk",
      "export/series1Shots.csv" => "junk",
      "export/myseries2.csv" => "junk"
    )

    assert_equal 1, parse(zip).strings.length
  end

  test "one unrecognized series fails the whole zip" do
    zip = zip_with("series1.csv" => labradar_csv([LABRADAR_SHOT]), "series2.csv" => "junk")

    assert_raises(ChronoImport::UnsupportedFormatError) { parse(zip) }
  end
end
