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

  def parse(source, **) = ChronoImport.parse(source, **)
end
