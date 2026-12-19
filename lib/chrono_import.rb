# frozen_string_literal: true

require_relative "chrono_import/version"
require_relative "chrono_import/errors"
require_relative "chrono_import/limits"
require_relative "chrono_import/values"
require_relative "chrono_import/text"
require_relative "chrono_import/clock"
require_relative "chrono_import/stats"
require_relative "chrono_import/parser"

# Parses chronograph export files into plain Ruby values.
module ChronoImport
  # Parser strategies in registration order; the first whose `detect` matches
  # a document parses it. Each one answers `format` and `detect(text)`, and
  # `new(text, clock:, limits:).parse` returns an array of ShotStrings.
  def self.strategies = @strategies ||= []

  def self.register(strategy_class)
    strategies << strategy_class
  end

  # source: an IO (anything with `read(length)`) or a String of file contents.
  # filename: accepted for formats that can't be told apart by content alone;
  #   no format needs it yet.
  # time_zone: the zone the file's wall-clock times are in. See Clock.
  def self.parse(source, filename: nil, time_zone: nil, limits: DEFAULT_LIMITS)
    Parser.new(source, time_zone: time_zone, limits: limits).parse
  end
end

require_relative "chrono_import/strategies/garmin_xero"
require_relative "chrono_import/strategies/lab_radar_lx"
