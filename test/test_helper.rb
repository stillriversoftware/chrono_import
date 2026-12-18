# frozen_string_literal: true

require "chrono_import"
require "minitest/autorun"
require "minitest/mock"
require_relative "support/fake_zones"
require_relative "support/exports"

class ChronoImportTest < Minitest::Test
  include Exports

  # Same `test "name" do` style as the apps.
  def self.test(name, &block)
    method_name = "test_#{name.gsub(/\W+/, "_")}"
    raise "Duplicate test: #{name}" if method_defined?(method_name)

    define_method(method_name, &block)
  end

  # Garmin dates currently take their year from today (see the known bug in
  # parse_test.rb), so tests that check one pin the clock.
  def in_2026(&) = Time.stub(:now, Time.utc(2026, 6, 1, 12), &)

  def parse(source, **) = ChronoImport.parse(source, **)
end
