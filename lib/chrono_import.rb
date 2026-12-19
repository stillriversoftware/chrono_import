# frozen_string_literal: true

require_relative "chrono_import/version"
require_relative "chrono_import/errors"
require_relative "chrono_import/limits"
require_relative "chrono_import/values"
require_relative "chrono_import/text"
require_relative "chrono_import/speed"
require_relative "chrono_import/fingerprint"
require_relative "chrono_import/fit"
require_relative "chrono_import/workbook"
require_relative "chrono_import/clock"
require_relative "chrono_import/stats"
require_relative "chrono_import/parser"

# Parses chronograph export files into plain Ruby values.
module ChronoImport
  # Parser strategies in registration order; the first whose `detect` matches
  # a document parses it. Each one answers:
  #   - `format`, a symbol naming the file format
  #   - `kind`, the kind of document it reads; see Parser#documents
  #   - `detect(document)`
  #   - `new(document, clock:, limits:).parse`, an array of ShotStrings
  # One whose files hold exact instants, not wall-clock times, also answers
  # `utc_times?` with true.
  def self.strategies = @strategies ||= []

  def self.register(strategy_class)
    strategies << strategy_class
  end

  # source: an IO (anything with `read(length)`) or a String of file contents.
  # filename: accepted for formats that can't be told apart by content alone;
  #   no format needs it yet.
  # formats: the format symbols to accept, or nil for all of them. A file in any
  #   other format is an UnsupportedFormatError.
  # time_zone: the zone the file's wall-clock times are in. See Clock.
  def self.parse(source, filename: nil, time_zone: nil, limits: DEFAULT_LIMITS, formats: nil)
    Parser.new(source, time_zone: time_zone, limits: limits, formats: formats).parse
  end
end

require_relative "chrono_import/strategies/garmin_xero"
require_relative "chrono_import/strategies/garmin_xlsx"
require_relative "chrono_import/strategies/garmin_fit"
require_relative "chrono_import/strategies/athlon_rangecraft"
require_relative "chrono_import/strategies/lab_radar_lx"
require_relative "chrono_import/strategies/lab_radar_v1"
require_relative "chrono_import/strategies/magneto_speed"
require_relative "chrono_import/strategies/shot_marker"
require_relative "chrono_import/strategies/two_box"

module ChronoImport
  # The first match wins, so the stricter of two similar formats goes first.
  register(Strategies::GarminXero)
  register(Strategies::GarminFit)
  register(Strategies::GarminXlsx)
  register(Strategies::AthlonRangecraft)
  register(Strategies::LabRadarV1)
  register(Strategies::LabRadarLx)
  register(Strategies::MagnetoSpeed)
  register(Strategies::ShotMarker)
  register(Strategies::TwoBox)
end
