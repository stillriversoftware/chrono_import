# frozen_string_literal: true

require_relative "lab_radar_lx"

module ChronoImport
  module Strategies
    # The original LabRadar's `SRxxxx Report.csv`, from its SD card. The same
    # layout as the LX's, apart from a block of `Units` lines and MM-DD-YYYY
    # dates. Deleted shots leave gaps in the shot IDs. The unit's per-shot
    # `ShotNNNN Track.csv` files have no shot table, so they aren't matched.
    class LabRadarV1 < LabRadarLx
      def self.format = :labradar_v1_csv

      def self.detect(raw)
        super && raw.match?(/^Units velocity;/i)
      end

      private

      def parse_date(text)
        month, day, year = text.match(/\A(\d{2})-(\d{2})-(\d{4})\z/)&.captures
        year ? "#{year}-#{month}-#{day}" : text
      end
    end
  end
end
