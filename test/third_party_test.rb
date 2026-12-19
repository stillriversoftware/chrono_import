# frozen_string_literal: true

require "test_helper"
require "chrono_import/fixtures"

# The samples no parser reads. Each must be turned away with one of this gem's
# errors: never a crash, never bad data. As a format is added, its samples go
# into READ and are tested with that parser.
class ThirdPartyTest < ChronoImportTest
  DIR = ChronoImport::Fixtures.root
  SAMPLES = ChronoImport::Fixtures.all.map { _1.delete_prefix("#{DIR}/") }

  LABRADAR_V1 = SAMPLES.grep(/ Report\.csv\z/).freeze

  SHOTVIEW = SAMPLES.grep(%r{\Agarmin-xero-c1/.*\.csv\z}).freeze

  READ = (LABRADAR_V1 + SHOTVIEW + SAMPLES.grep(%r{\A(?:magnetospeed|shotmarker|twobox-chrono)/|\.(?:fit|xlsx)\z})).freeze

  test "the samples are present" do
    assert_equal 25, SAMPLES.length
    assert_equal 2, LABRADAR_V1.length
    assert_equal 9, SHOTVIEW.length
  end

  (SAMPLES - READ).each do |path|
    test "#{path} is unsupported" do
      File.open(File.join(DIR, path), "rb") do |io|
        assert_raises(ChronoImport::UnsupportedFormatError) { parse(io, filename: File.basename(path)) }
      end
    end
  end
end
