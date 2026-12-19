# frozen_string_literal: true

require "test_helper"
require "chrono_import/fixtures"
require "fileutils"
require "open3"
require "rbconfig"
require "tmpdir"

class FixturesTest < ChronoImportTest
  Fixtures = ChronoImport::Fixtures
  LIB = File.expand_path("../lib", __dir__)

  test "all lists every sample as a sorted absolute path" do
    assert_equal 25, Fixtures.all.length
    assert_equal Fixtures.all.sort, Fixtures.all
    assert Fixtures.all.all? { |path| File.absolute_path?(path) && File.file?(path) }
  end

  test "all leaves out documentation and licenses" do
    assert_path_exists File.join(Fixtures.root, "NOTICE.md")
    assert_path_exists File.join(Fixtures.root, "licenses")

    assert_empty Fixtures.all.grep(/\.md\z/)
    assert_empty Fixtures.all.grep(%r{/licenses/})
  end

  test "devices lists the device folders" do
    assert_equal %w[athlon-rangecraft garmin-xero-c1 labradar-v1 magnetospeed shotmarker twobox-chrono], Fixtures.devices
  end

  test "all and each take a device" do
    shotmarker = %w[07 14 19].map { |day| File.join(Fixtures.root, "shotmarker/SM_shotslog_Jan_#{day}.csv") }

    assert_equal shotmarker, Fixtures.all("shotmarker")
    assert_equal shotmarker, Fixtures.each("shotmarker").to_a
    assert_equal Fixtures.all, Fixtures.devices.flat_map { |device| Fixtures.all(device) }
    assert_empty Fixtures.all("shot")
    assert_empty Fixtures.all("licenses")
  end

  test "each yields every path, or returns an enumerator" do
    yielded = []
    Fixtures.each { |path| yielded << path }

    assert_equal Fixtures.all, yielded
    assert_instance_of Enumerator, Fixtures.each
    assert_equal Fixtures.all, Fixtures.each.to_a
  end

  test "path finds one sample" do
    path = Fixtures.path("garmin-xero-c1/Shotview_i.csv")

    assert_equal File.join(Fixtures.root, "garmin-xero-c1/Shotview_i.csv"), path
    assert_path_exists path
  end

  test "path refuses a missing file and a folder" do
    ["garmin-xero-c1/nope.csv", "garmin-xero-c1"].each do |relative|
      error = assert_raises(ArgumentError) { Fixtures.path(relative) }
      assert_match(/no such sample/i, error.message)
    end
  end

  test "path refuses anything outside the samples folder" do
    real_file_outside = "../hlp/garmin_xero_sample.csv"
    assert_path_exists File.expand_path(real_file_outside, Fixtures.root)

    [real_file_outside, "shotmarker/../#{real_file_outside}", GARMIN_CSV].each do |relative|
      error = assert_raises(ArgumentError) { Fixtures.path(relative) }
      assert_match(/outside/i, error.message)
    end
  end

  test "every method raises Unavailable in a built gem, which has no test folder" do
    script = <<~RUBY
      require "chrono_import/fixtures"
      F = ChronoImport::Fixtures
      [-> { F.root }, -> { F.path("a") }, -> { F.all }, -> { F.each {} }, -> { F.devices }].each do |call|
        call.call
        print "returned "
      rescue ChronoImport::Error => e
        print e.class, " "
      end
    RUBY

    Dir.mktmpdir do |dir|
      FileUtils.cp_r(LIB, dir)
      assert_equal ["ChronoImport::Fixtures::Unavailable"] * 5, run_ruby(File.join(dir, "lib"), script).split
    end
  end

  test "the main require doesn't load this helper" do
    assert_equal "nil", run_ruby(LIB, 'require "chrono_import"; print defined?(ChronoImport::Fixtures).inspect')
  end

  test "the ShotMarker files name no shooters" do
    counts = Fixtures.all("shotmarker").map do |path|
      names = File.binread(path).scan(/^[A-Z][a-z]{2} \d{1,2} \d{4},([^,]*),/).flatten.map(&:strip)

      names.each { |name| assert_match(/\AString \d+\z/, name) }
      assert_equal (1..names.length).map { |n| "String #{n}" }, names
      names.length
    end

    assert_equal [53, 61, 2], counts
  end

  private

  def run_ruby(lib, script)
    out, status = Open3.capture2e(RbConfig.ruby, "-I", lib, "-e", script)
    assert_predicate status, :success?, out
    out
  end
end
