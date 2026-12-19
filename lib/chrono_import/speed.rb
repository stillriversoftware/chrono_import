# frozen_string_literal: true

module ChronoImport
  # Converts the speeds files hold into the fps the apps store.
  module Speed
    METERS_PER_FOOT = 0.3048

    module_function

    # The Shot fields for one speed. unit is "fps" or "m/s".
    def attributes(value, unit)
      fps = (unit == "m/s") ? (value / METERS_PER_FOOT).round(2) : value
      {velocity_fps: fps, original_value: value, original_unit: unit}
    end

    # "FPS", "ft/s", "MPS" and so on. Returns nil for anything else.
    def unit(text)
      case text.to_s.strip.downcase
      when "fps", "ft/s" then "fps"
      when "mps", "m/s" then "m/s"
      end
    end
  end
end
