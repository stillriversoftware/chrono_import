# frozen_string_literal: true

require "test_helper"
require "open3"
require "rbconfig"

class PackagingTest < ChronoImportTest
  ROOT = File.expand_path("..", __dir__)
  SPEC = Gem::Specification.load(File.join(ROOT, "chrono_import.gemspec"))

  test "the built gem leaves out the tests and sample files" do
    assert_empty SPEC.files.grep(%r{\Atest/})
    assert_empty SPEC.files.reject { |path| File.file?(File.join(ROOT, path)) }
    assert_includes SPEC.files, "lib/chrono_import.rb"
    assert_equal Dir.glob("lib/**/*.rb", base: ROOT).sort, SPEC.files.grep(/\Alib/).sort
  end

  test "runtime dependencies are exactly the approved ones" do
    assert_equal %w[bigdecimal csv rubyzip], SPEC.runtime_dependencies.map(&:name).sort
  end

  test "loads and parses in a clean process, without Rails or tzinfo" do
    script = <<~RUBY
      require "chrono_import"
      abort "Rails code was loaded" if defined?(ActiveSupport) || defined?(TZInfo)
      print ChronoImport.parse(File.open(ARGV[0])).strings.first.shots.length
    RUBY
    out, status = Open3.capture2e(RbConfig.ruby, "-w", "-I", File.join(ROOT, "lib"), "-e", script, GARMIN_CSV)

    assert_predicate status, :success?, out
    assert_equal "3", out.lines.last
    assert_empty out.lines.select { |line| line.include?(ROOT) && line.include?("warning") }
  end
end
