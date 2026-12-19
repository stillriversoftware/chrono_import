# frozen_string_literal: true

module ChronoImport
  # What ChronoImport.parse returns.
  Result = Data.define(:format, :parser_version, :strings)

  # One string of shots. Named ShotString so it can't be mistaken for ::String.
  ShotString = Data.define(:started_at, :notes, :shots)

  # One shot. clean_bore and cold_bore are nil when the file doesn't say.
  Shot = Data.define(:number, :velocity_fps, :recorded_at, :clean_bore, :cold_bore, :notes) do
    def initialize(number:, velocity_fps:, recorded_at: nil, clean_bore: nil, cold_bore: nil, notes: nil)
      super
    end
  end
end
