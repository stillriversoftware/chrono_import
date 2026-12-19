# frozen_string_literal: true

require "test_helper"
require "digest"

# The fields every format fills in: file hash, fingerprint, device, speeds as
# written, and the formats option.
class OutputTest < ChronoImportTest
  test "file_sha256 is the hash of the file exactly as received" do
    [GARMIN_CSV, LABRADAR_CSV, LABRADAR_MULTI_ZIP].each do |path|
      expected = Digest::SHA256.file(path).hexdigest

      assert_equal expected, parse(File.binread(path)).file_sha256
      assert_equal expected, File.open(path, "rb") { |io| parse(io) }.file_sha256
    end

    bom = "\xEF\xBB\xBF" + File.read(GARMIN_CSV)
    assert_equal Digest::SHA256.hexdigest(bom), parse(bom).file_sha256
  end

  # Apps store fingerprints. If this fails, every stored one has stopped
  # matching: see Fingerprint before changing the expected value.
  test "a fingerprint never changes" do
    content = "v1|LBR0001|2026-02-28T15:37:00|2|2500.0|2510.3"
    string = parse(labradar_csv([LABRADAR_SHOT, LABRADAR_SHOT.sub("0001;2500.00", "0002;2510.26")])).strings.first

    assert_equal Digest::SHA256.hexdigest(content), string.fingerprint
    assert_equal "b26916dd30a47c38a8850b6d5ad435d3d882f8f16f11c797e29939256d1859b6", string.fingerprint
  end

  test "a fingerprint doesn't depend on the zone or the file the string came in" do
    alone = parse(File.binread(LABRADAR_CSV)).strings.first
    eastern = parse(File.binread(LABRADAR_CSV), time_zone: FakeEasternZone.new).strings.first
    zipped = parse(File.binread(LABRADAR_SINGLE_ZIP)).strings.first

    refute_equal alone.started_at, eastern.started_at
    assert_equal [alone.fingerprint], [eastern, zipped].map(&:fingerprint).uniq
  end

  test "a fingerprint changes with the device, the time, a speed or a missing shot" do
    shots = [LABRADAR_SHOT, LABRADAR_SHOT.sub("0001;2500.00", "0002;2510.00")]
    csv = labradar_csv(shots)
    variants = [csv, csv.sub("LBR0001", "LBR0002"), csv.gsub("15:37", "15:38"), csv.sub("2510.00", "2510.10"),
      labradar_csv(shots.first(1))]

    assert_equal variants.length, variants.map { |text| parse(text).strings.first.fingerprint }.uniq.length
    assert_equal parse(csv).strings.first.fingerprint,
      parse(csv.sub("2510.00", "2510.04")).strings.first.fingerprint, "rounds to 0.1 fps"
  end

  test "every string in a zip has its own fingerprint" do
    fingerprints = parse(File.binread(LABRADAR_MULTI_ZIP)).strings.map(&:fingerprint)

    assert_equal 5, fingerprints.uniq.length
  end

  test "shots keep the speed as the file gives it" do
    fps = parse(File.read(GARMIN_CSV)).strings.first.shots.first
    metric = parse(garmin_csv(["1, 800.0, , , , , , ,"]).sub("SPEED (FPS)", "SPEED (MPS)")).strings.first.shots.first

    assert_equal [2519.0, "fps"], [fps.original_value, fps.original_unit]
    assert_equal [2624.67, 800.0, "m/s"], [metric.velocity_fps, metric.original_value, metric.original_unit]
  end

  test "device, location and conditions say what the file knows" do
    labradar = parse(File.read(LABRADAR_CSV)).strings.first
    garmin = parse(File.read(GARMIN_CSV)).strings.first

    assert_equal "LBR0000000000000000001", labradar.device_id
    assert_nil garmin.device_id
    [labradar, garmin].each do |string|
      assert_equal :muzzle, string.velocity_location
      assert_nil string.conditions
      refute string.shots.any?(&:excluded)
    end
  end

  test "formats limits what is accepted" do
    garmin = File.read(GARMIN_CSV)

    assert_equal :garmin_shotview_csv, parse(garmin, formats: [:garmin_shotview_csv]).format
    [[:labradar_series_csv], []].each do |formats|
      error = assert_raises(ChronoImport::UnsupportedFormatError) { parse(garmin, formats: formats) }
      assert_match(/no chronograph parser matched/i, error.message)
    end
  end
end
