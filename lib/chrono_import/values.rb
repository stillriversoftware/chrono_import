# frozen_string_literal: true

module ChronoImport
  # What ChronoImport.parse returns. file_sha256 identifies the exact file.
  Result = Data.define(:format, :parser_version, :strings, :file_sha256) do
    def initialize(format:, parser_version:, strings:, file_sha256: nil)
      super
    end
  end

  # One string of shots. Named ShotString so it can't be mistaken for ::String.
  #
  # started_at is nil when the file holds no date; the app has to ask for one.
  # velocity_location is :muzzle, or :target for a device at the target.
  # conditions is nil when the file records none. See Fingerprint for that field.
  ShotString = Data.define(:started_at, :notes, :shots, :device_id, :conditions, :velocity_location, :fingerprint) do
    def initialize(started_at:, shots:, notes: nil, device_id: nil, conditions: nil, velocity_location: :muzzle,
      fingerprint: nil)
      super
    end
  end

  # One shot. clean_bore and cold_bore are nil when the file doesn't say.
  # original_value and original_unit ("fps" or "m/s") are the speed as the file
  # gives it. excluded is true for a shot the file itself marks as not counting.
  Shot = Data.define(:number, :velocity_fps, :recorded_at, :clean_bore, :cold_bore, :notes,
    :original_value, :original_unit, :excluded) do
    def initialize(number:, velocity_fps:, recorded_at: nil, clean_bore: nil, cold_bore: nil, notes: nil,
      original_value: velocity_fps, original_unit: "fps", excluded: false)
      super
    end
  end

  # A number and its unit, such as 62.0 and "°F".
  Measurement = Data.define(:value, :unit)

  # Shooting conditions. Each is a Measurement, or nil when it wasn't recorded.
  Conditions = Data.define(:temperature, :humidity, :pressure, :wind_speed, :wind_direction) do
    def initialize(temperature: nil, humidity: nil, pressure: nil, wind_speed: nil, wind_direction: nil)
      super
    end

    def empty? = to_h.values.none?
  end
end
