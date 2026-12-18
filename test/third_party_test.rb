# frozen_string_literal: true

require "test_helper"

# No parser handles these formats yet. Until one does, each real export must be
# turned away with one of this gem's errors: never a crash, never bad data. As
# a format is added, move its files out of here and into that parser's tests.
class ThirdPartyTest < ChronoImportTest
  DIR = File.join(FILES, "third_party")
  SAMPLES = Dir.glob("**/*", base: DIR).select { |path| File.file?(File.join(DIR, path)) } - ["SOURCES.md"]

  # LabRadar V1 looks like the LX format, but its MM-DD-YYYY dates aren't read yet.
  LABRADAR_V1 = ["labradar-v1/SR0003 Report.csv", "labradar-v1/SR0004 Report.csv"].freeze

  test "the samples are present" do
    assert_equal 10, SAMPLES.length
    assert_empty LABRADAR_V1 - SAMPLES
  end

  (SAMPLES - LABRADAR_V1).each do |path|
    test "#{path} is unsupported" do
      File.open(File.join(DIR, path), "rb") do |io|
        assert_raises(ChronoImport::UnsupportedFormatError) { parse(io, filename: File.basename(path)) }
      end
    end
  end

  LABRADAR_V1.each do |path|
    test "#{path} is refused rather than imported with a wrong date" do
      error = assert_raises(ChronoImport::ParseError) { parse(File.binread(File.join(DIR, path))) }

      assert_match(/could not determine the date/i, error.message)
    end
  end
end
