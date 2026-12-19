# frozen_string_literal: true

require "test_helper"
require "chrono_import/fixtures"

# No parser handles most of these formats yet. Until one does, each real export must be
# turned away with one of this gem's errors: never a crash, never bad data. As
# a format is added, move its files out of here and into that parser's tests.
class ThirdPartyTest < ChronoImportTest
  DIR = ChronoImport::Fixtures.root
  SAMPLES = ChronoImport::Fixtures.all.map { _1.delete_prefix("#{DIR}/") }

  LABRADAR_V1 = SAMPLES.grep(/ Report\.csv\z/).freeze

  # Read by the Garmin parser; see shotview_test.rb.
  SHOTVIEW = SAMPLES.grep(%r{\Agarmin-xero-c1/.*\.csv\z}).freeze

  test "the samples are present" do
    assert_equal 25, SAMPLES.length
    assert_equal 2, LABRADAR_V1.length
    assert_equal 9, SHOTVIEW.length
  end

  (SAMPLES - LABRADAR_V1 - SHOTVIEW).each do |path|
    test "#{path} is unsupported" do
      File.open(File.join(DIR, path), "rb") do |io|
        assert_raises(ChronoImport::UnsupportedFormatError) { parse(io, filename: File.basename(path)) }
      end
    end
  end
end
