# frozen_string_literal: true

module ChronoImport
  # Bounds on an upload. These aren't tuned to anything: they're simply far
  # above a real export (10 files, 16 KB uncompressed for a five-series range
  # trip, 61 strings in a ShotMarker export) and far below anything that could exhaust memory while we read
  # entries into strings.
  Limits = Data.define(
    :upload_bytes,
    :archive_entries,
    :documents,
    :entry_bytes,
    :expanded_bytes,
    :sessions,
    :shots_per_session,
    :total_shots
  )

  DEFAULT_LIMITS = Limits.new(
    upload_bytes: 10 * 1024 * 1024,
    archive_entries: 1_000,
    documents: 50,
    entry_bytes: 5 * 1024 * 1024,
    expanded_bytes: 20 * 1024 * 1024,
    sessions: 200,
    shots_per_session: 1_000,
    total_shots: 5_000
  )
end
