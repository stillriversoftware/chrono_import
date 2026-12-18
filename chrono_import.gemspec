# frozen_string_literal: true

require_relative "lib/chrono_import/version"

Gem::Specification.new do |spec|
  spec.name = "chrono_import"
  spec.version = ChronoImport::VERSION
  spec.authors = ["Still River Software"]
  spec.summary = "Parses chronograph export files into plain Ruby values."
  spec.description = "Shared by HandloaderPro and ShootingLogPro so both apps read chronograph exports the same way."
  spec.homepage = "https://github.com/stillriversoftware/chrono_import"
  spec.required_ruby_version = ">= 4.0"

  # Private gem, installed from git. Refuse an accidental `gem push`.
  spec.metadata["allowed_push_host"] = "https://gems.invalid"

  # test/ stays out: the apps don't need the sample files.
  spec.files = Dir.glob("lib/**/*.rb", base: __dir__) + ["README.md", "CHANGELOG.md"]
  spec.require_paths = ["lib"]

  # All three are separate gems on Ruby 4, not default ones.
  spec.add_dependency "bigdecimal", ">= 3.1"
  spec.add_dependency "csv", "~> 3.3"
  spec.add_dependency "rubyzip", ">= 2.4", "< 4.0"
end
