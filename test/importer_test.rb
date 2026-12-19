# frozen_string_literal: true

require "test_helper"

# Moved from HandloaderPro's ChronographCsvImporterTest.
class ImporterTest < ChronoImportTest
  test "parses the Garmin Xero sample into one string" do
    csv = File.read(GARMIN_CSV)
    results = parse(csv).strings

    # A Garmin export describes a single session, but the contract is always
    # an array so the caller can treat both formats the same way.
    assert_equal 1, results.length
    result = results.first

    assert_equal 3, result.shots.length
    assert_equal [1, 2, 3], result.shots.map(&:number)
    assert_in_delta 2519.0, result.shots[0].velocity_fps, 0.01
    assert_in_delta 2469.0, result.shots[1].velocity_fps, 0.01
    assert_in_delta 2484.2, result.shots[2].velocity_fps, 0.01

    # session DATE parsed
    assert_equal 2026, result.started_at.year
    assert_equal 2, result.started_at.month
    assert_equal 14, result.started_at.day

    # SESSION NOTE is empty string in the sample → stored as nil
    assert_nil result.notes

    # per-shot recorded_at combined from session date + shot time
    assert_kind_of Time, result.shots[0].recorded_at
    assert_equal 14, result.shots[0].recorded_at.day
  end

  test "strips a UTF-8 BOM if present" do
    csv = "\xEF\xBB\xBF" + File.read(GARMIN_CSV)
    results = parse(csv).strings
    assert_equal 3, results.first.shots.length
  end

  test "accepts an IO object as well as a string" do
    File.open(GARMIN_CSV, "r") do |io|
      results = parse(io).strings
      assert_equal 3, results.first.shots.length
    end
  end

  test "raises UnsupportedFormatError when no strategy matches" do
    assert_raises(ChronoImport::UnsupportedFormatError) do
      parse("name,value\nfoo,1\n").strings
    end
  end

  test "GarminXero detect matches the sample but not arbitrary CSV" do
    assert ChronoImport::Strategies::GarminXero.detect(File.read(GARMIN_CSV))
    refute ChronoImport::Strategies::GarminXero.detect("a,b,c\n1,2,3\n")
  end

  test "GarminXero promotes CSV::MalformedCSVError to ParseError" do
    # Liberal_parsing tolerates most malformed CSVs in practice, so a
    # naturally-broken payload is hard to construct. Stub CSV.parse to
    # raise — what we're verifying is the rescue path, not the parser.
    CSV.stub :parse, ->(*) { raise CSV::MalformedCSVError.new("synthetic", 1) } do
      error = assert_raises(ChronoImport::ParseError) do
        parse(File.read(GARMIN_CSV)).strings
      end
      assert_match(/Malformed CSV/, error.message)
    end
  end

  # --- LabRadar LX ---------------------------------------------------------

  test "LabRadarLx detect matches a series CSV but not the Garmin sample" do
    assert ChronoImport::Strategies::LabRadarLx.detect(File.read(LABRADAR_CSV))
    refute ChronoImport::Strategies::LabRadarLx.detect(File.read(GARMIN_CSV))
    refute ChronoImport::Strategies::LabRadarLx.detect("a;b;c\n1;2;3\n")
  end

  test "parses a bare LabRadar series CSV" do
    results = parse(File.read(LABRADAR_CSV)).strings

    assert_equal 1, results.length
    result = results.first

    # V0 (muzzle velocity) is the imported column — not the downrange V20.33.
    assert_equal 8, result.shots.length
    assert_equal (1..8).to_a, result.shots.map(&:number)
    assert_in_delta 2480.04, result.shots.first.velocity_fps, 0.01
    assert_in_delta 2595.57, result.shots.last.velocity_fps, 0.01

    # The series carries no session-level timestamp; it comes from shot one.
    started_at = result.started_at
    assert_equal Date.new(2026, 2, 28), started_at.to_date
    assert_equal 15, started_at.hour
    assert_equal 37, started_at.min
    assert_equal started_at, result.shots.first.recorded_at

    # Conditions are all zero in this export, so notes carry only the
    # series/device line.
    assert_equal "LabRadar series 005 (LBR0000000000000000001)", result.notes
  end

  test "parses a single-series LabRadar zip" do
    results = parse(File.binread(LABRADAR_SINGLE_ZIP)).strings

    assert_equal 1, results.length
    assert_equal 8, results.first.shots.length
    assert_in_delta 2480.04, results.first.shots.first.velocity_fps, 0.01
  end

  test "parses a multi-series LabRadar zip into one result per series, in firing order" do
    results = parse(File.binread(LABRADAR_MULTI_ZIP)).strings

    # Five series — the seriesNShots.csv restatements in the same archive
    # must not produce a second set of sessions.
    assert_equal 5, results.length
    assert_equal [5, 8, 7, 7, 8], results.map { |r| r.shots.length }
    assert_equal 35, results.sum { |r| r.shots.length }

    assert_equal (1..5).map { |n| "LabRadar series #{format("%03d", n)} (LBR0000000000000000001)" },
      results.map(&:notes)

    # Ordered by series number, which is also the order they were shot.
    occurred = results.map(&:started_at)
    assert_equal occurred.sort, occurred
    assert_equal ["15:14", "15:19", "15:25", "15:32", "15:37"], occurred.map { |t| t.strftime("%H:%M") }

    # Each series restarts shot numbering at 1.
    assert_equal [1, 1, 1, 1, 1], results.map { |r| r.shots.first.number }
  end

  test "skips shots the radar got no muzzle reading for" do
    csv = labradar_csv([
      "0001;2500.00;2450.00;2900.00;2800.00;370.00;9.72;2026-02-28;15:37;",
      "0002;0;0;0;0;0;9.72;2026-02-28;15:37;",
      "0003;2510.00;2460.00;2910.00;2810.00;371.00;9.72;2026-02-28;15:38;"
    ])
    result = parse(csv).strings.first

    # The 0 fps row is dropped, and the survivors are renumbered 1..2 rather
    # than keeping the file's 1 and 3.
    assert_equal 2, result.shots.length
    assert_equal [1, 2], result.shots.map(&:number)
    assert_in_delta 2510.00, result.shots.last.velocity_fps, 0.01
  end

  test "locates columns by header name so downrange distances can vary" do
    # A unit configured with one downrange distance instead of five puts Date
    # and Time in different columns.
    csv = labradar_csv(
      ["0001;2500.00;2900.00;9.72;2026-02-28;15:37;"],
      header: "Shot ID;V0;Ke0;Proj. Weight;Date;Time"
    )
    result = parse(csv).strings.first

    assert_in_delta 2500.00, result.shots.first.velocity_fps, 0.01
    assert_equal Date.new(2026, 2, 28), result.started_at.to_date
    assert_equal 37, result.started_at.min
  end

  test "reads recorded shooting conditions, and keeps them out of the notes" do
    csv = labradar_csv(
      ["0001;2500.00;2450.00;2900.00;2800.00;370.00;9.72;2026-02-28;15:37;"],
      notes: "Load development, 41.5gr",
      temperature: "62", humidity: "41", pressure: "1013", wind_speed: "4", wind_dir: "270"
    )
    result = parse(csv).strings.first

    assert_equal <<~NOTES.strip, result.notes
      Load development, 41.5gr
      LabRadar series 007 (LBR0001)
    NOTES
    assert_equal(
      {temperature: [62.0, "°F"], humidity: [41.0, "%"], pressure: [1013.0, "mbar"],
       wind_speed: [4.0, "mph"], wind_direction: [270.0, "°"]},
      result.conditions.to_h.transform_values { |measurement| [measurement.value, measurement.unit] }
    )
  end

  test "omits conditions the unit left at zero" do
    csv = labradar_csv(
      ["0001;2500.00;2450.00;2900.00;2800.00;370.00;9.72;2026-02-28;15:37;"],
      temperature: "62"
    )
    result = parse(csv).strings.first

    assert_equal "LabRadar series 007 (LBR0001)", result.notes
    assert_equal ChronoImport::Conditions.new(temperature: ChronoImport::Measurement.new(value: 62.0, unit: "°F")),
      result.conditions
  end

  test "ignores a series that was exported with no shots" do
    zip = zip_with(
      "series1.csv" => labradar_csv([], series: "001"),
      "series2.csv" => labradar_csv(
        ["0001;2500.00;2450.00;2900.00;2800.00;370.00;9.72;2026-02-28;15:37;"],
        series: "002"
      )
    )
    results = parse(zip).strings

    assert_equal 1, results.length
    assert_equal "LabRadar series 002 (LBR0001)", results.first.notes
  end

  test "raises ParseError when every series in the archive is empty" do
    zip = zip_with("series1.csv" => labradar_csv([], series: "001"))

    error = assert_raises(ChronoImport::ParseError) do
      parse(zip).strings
    end
    assert_match(/no shot rows/i, error.message)
  end

  test "raises UnsupportedFormatError for a zip with no series files" do
    zip = zip_with("readme.txt" => "not a chronograph export")

    error = assert_raises(ChronoImport::UnsupportedFormatError) do
      parse(zip).strings
    end
    assert_match(/no LabRadar series files/i, error.message)
  end

  test "reports a corrupt zip as a parse failure rather than crashing" do
    # Only the leading magic bytes mark a file as a zip, so a truncated upload
    # gets this far and then blows up inside rubyzip. It has to surface as
    # ParseError or the controller lets it escape as a 500.
    truncated = File.binread(LABRADAR_MULTI_ZIP)[0, 400]

    error = assert_raises(ChronoImport::ParseError) do
      parse(truncated).strings
    end
    assert_match(/could not read this zip/i, error.message)
  end

  test "rejects an archive with more entries than a real export could hold" do
    files = (1..(ChronoImport::DEFAULT_LIMITS.archive_entries + 1)).to_h do |n|
      ["series#{n}.csv", "x"]
    end

    assert_raises(ChronoImport::LimitExceededError) do
      parse(zip_with(files)).strings
    end
  end

  test "stops reading an IO once the upload byte limit is exceeded" do
    io = StringIO.new("x" * 100)

    error = assert_raises(ChronoImport::LimitExceededError) do
      parse(io, limits: limits(upload_bytes: 32)).strings
    end

    assert_equal "File is too large to import", error.message
    assert_equal 33, io.pos
  end

  test "rejects an oversized string before parsing" do
    error = assert_raises(ChronoImport::LimitExceededError) do
      parse("x" * 33, limits: limits(upload_bytes: 32)).strings
    end

    assert_equal "File is too large to import", error.message
  end

  test "enforces entry bytes while reading instead of trusting zip metadata" do
    entry = Struct.new(:name, :size, :content) do
      def file? = true
    end.new("series1.csv", 1, "x" * 33)
    archive = Class.new do
      def initialize(entries)
        @entries = entries.each
      end

      def get_next_entry
        entry = @entries.next
        @content = StringIO.new(entry.content)
        entry
      rescue StopIteration
        nil
      end

      def read(length) = @content.read(length)
    end.new([entry])
    open_buffer = ->(_buffer, &block) { block.call(archive) }

    Zip::InputStream.stub(:open, open_buffer) do
      error = assert_raises(ChronoImport::LimitExceededError) do
        parse("PK\x03\x04", limits: limits(entry_bytes: 32)).strings
      end

      assert_equal "A series file is too large to import", error.message
    end
  end

  test "rejects cumulative archive expansion across otherwise valid entries" do
    zip = zip_with("series1.csv" => "x" * 30, "series2.csv" => "y" * 30)

    error = assert_raises(ChronoImport::LimitExceededError) do
      parse(zip, limits: limits(entry_bytes: 40, expanded_bytes: 50)).strings
    end

    assert_match(/expands beyond the import limit/i, error.message)
  end

  test "rejects more matching series documents than allowed" do
    zip = zip_with("series1.csv" => "x", "series2.csv" => "y")

    error = assert_raises(ChronoImport::LimitExceededError) do
      parse(zip, limits: limits(documents: 1)).strings
    end

    assert_match(/too many series files/i, error.message)
  end

  test "rejects a session with too many shots" do
    rows = (1..3).map do |number|
      format("%04d;2500.00;2450.00;2900.00;2800.00;370.00;9.72;2026-02-28;15:37;", number)
    end

    error = assert_raises(ChronoImport::LimitExceededError) do
      parse(labradar_csv(rows), limits: limits(shots_per_session: 2)).strings
    end

    assert_match(/session contains too many shots/i, error.message)
  end

  test "applies the per-session shot limit to Garmin exports" do
    error = File.open(GARMIN_CSV) do |file|
      assert_raises(ChronoImport::LimitExceededError) do
        parse(file, limits: limits(shots_per_session: 2)).strings
      end
    end

    assert_match(/session contains too many shots/i, error.message)
  end

  test "counts LabRadar rows without a muzzle reading toward the source shot limit" do
    rows = (1..3).map do |number|
      format("%04d;0;0;0;0;0;9.72;2026-02-28;15:37;", number)
    end

    error = assert_raises(ChronoImport::LimitExceededError) do
      parse(labradar_csv(rows), limits: limits(shots_per_session: 2)).strings
    end

    assert_match(/session contains too many shots/i, error.message)
  end

  test "rejects too many total shots across otherwise valid sessions" do
    series = ->(number) {
      labradar_csv(
        [
          "0001;2500.00;2450.00;2900.00;2800.00;370.00;9.72;2026-02-28;15:37;",
          "0002;2510.00;2460.00;2910.00;2810.00;371.00;9.72;2026-02-28;15:38;"
        ],
        series: format("%03d", number)
      )
    }
    zip = zip_with("series1.csv" => series.call(1), "series2.csv" => series.call(2))

    error = assert_raises(ChronoImport::LimitExceededError) do
      parse(zip, limits: limits(total_shots: 3)).strings
    end

    assert_match(/file contains too many shots/i, error.message)
  end

  test "rejects too many parsed sessions" do
    zip = zip_with(
      "series1.csv" => labradar_csv([
        "0001;2500.00;2450.00;2900.00;2800.00;370.00;9.72;2026-02-28;15:37;"
      ], series: "001"),
      "series2.csv" => labradar_csv([
        "0001;2510.00;2460.00;2910.00;2810.00;371.00;9.72;2026-02-28;15:38;"
      ], series: "002")
    )

    error = assert_raises(ChronoImport::LimitExceededError) do
      parse(zip, limits: limits(sessions: 1)).strings
    end

    assert_match(/file contains too many sessions/i, error.message)
  end

  test "accepts an archive exactly at every configured resource boundary" do
    series = ->(number) {
      labradar_csv(
        [
          "0001;2500.00;2450.00;2900.00;2800.00;370.00;9.72;2026-02-28;15:37;",
          "0002;2510.00;2460.00;2910.00;2810.00;371.00;9.72;2026-02-28;15:38;"
        ],
        series: format("%03d", number)
      )
    }
    documents = {"series1.csv" => series.call(1), "series2.csv" => series.call(2)}
    zip = zip_with(documents)
    exact_limits = limits(
      upload_bytes: zip.bytesize,
      archive_entries: documents.length,
      documents: documents.length,
      entry_bytes: documents.values.map(&:bytesize).max,
      expanded_bytes: documents.values.sum(&:bytesize),
      sessions: documents.length,
      shots_per_session: 2,
      total_shots: 4
    )

    sessions = parse(StringIO.new(zip), limits: exact_limits).strings

    assert_equal 2, sessions.length
    assert_equal [2, 2], sessions.map { |session| session.shots.length }
  end
end
