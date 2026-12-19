# frozen_string_literal: true

require "digest"

module ChronoImport
  # Identifies a string by its content, so an app can spot one it already has
  # even when it arrives in a different file.
  #
  # Apps store these. Changing what goes in makes every stored fingerprint
  # useless, so a change needs a new VERSION prefix and a plan for old ones.
  module Fingerprint
    VERSION = "v1"

    module_function

    # utc: true when the file records exact instants. Otherwise it records
    # wall-clock times, which are used as written so that the zone the file was
    # read in doesn't matter.
    def of(string, utc: false)
      time = utc ? string.started_at&.getutc : string.started_at
      velocities = string.shots.map { |shot| format("%.1f", shot.velocity_fps) }

      Digest::SHA256.hexdigest(
        [VERSION, string.device_id, time&.strftime("%Y-%m-%dT%H:%M:%S"), velocities.length, *velocities].join("|")
      )
    end
  end
end
