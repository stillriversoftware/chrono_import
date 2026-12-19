# frozen_string_literal: true

require_relative "errors"

module ChronoImport
  # Finds this repository's real sample exports, so the apps' tests can use them
  # without copying them. Not loaded by `require "chrono_import"`; tests load it
  # with `require "chrono_import/fixtures"`.
  #
  # Needs the gem installed from git, where Bundler checks out test/ too. A
  # built gem ships only lib/.
  module Fixtures
    # The samples aren't here, because this is a built gem.
    class Unavailable < Error; end

    ROOT = File.expand_path("../../test/fixtures/files/third_party", __dir__)

    # Licenses and documentation, relative to ROOT.
    NOT_SAMPLES = %r{\A(?:licenses/|[^/]+\.md\z)}

    module_function

    def root
      return ROOT if File.directory?(ROOT)

      raise Unavailable, "No sample files at #{ROOT}. Install chrono_import from git to use them."
    end

    # The absolute path of one file, such as "garmin-xero-c1/Shotview_i.csv".
    def path(relative)
      full = File.expand_path(relative, root)
      raise ArgumentError, "Outside the samples folder: #{relative}" unless full.start_with?("#{root}/")
      raise ArgumentError, "No such sample: #{relative}" unless File.file?(full)

      full
    end

    # Absolute paths of every sample, or of one device's, sorted.
    def all(device = nil)
      paths = Dir.glob("**/*", base: root).select { |relative| File.file?(File.join(root, relative)) }
      paths = paths.grep_v(NOT_SAMPLES)
      paths = paths.select { |relative| relative.start_with?("#{device}/") } if device
      paths.sort.map { |relative| File.join(root, relative) }
    end

    def each(device = nil, &)
      return enum_for(:each, device) unless block_given?

      all(device).each(&)
    end

    # The device folder names, sorted.
    def devices
      all.map { |path| path.delete_prefix("#{root}/").split("/").first }.uniq
    end
  end
end
