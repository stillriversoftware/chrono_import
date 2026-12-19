# chrono_import

Parses chronograph export files into plain Ruby values. HandloaderPro and ShootingLogPro share it so
both read a file the same way. It has no Rails dependency and never touches a database.

```ruby
gem "chrono_import", github: "stillriversoftware/chrono_import", tag: "v0.2.0"
```

```ruby
result = ChronoImport.parse(io, filename: "series1.csv", time_zone: Time.zone)
result.format         # such as :garmin_shotview_csv; see Formats
result.parser_version # "0.2.0"
result.strings.each do |string|
  string.started_at
  string.notes
  string.shots.each { |shot| [shot.number, shot.velocity_fps, shot.recorded_at] }
end

stats = ChronoImport::Stats.new(velocities) # sample SD (n-1)
stats = ChronoImport::Stats.parse("2843\n2851")
```

## Formats

| Format | Symbol | File |
| --- | --- | --- |
| Garmin Xero, ShotView app (English or German, fps or m/s) | `:garmin_shotview_csv` | one CSV per string |
| Garmin ShotView app, Excel export | `:garmin_shotview_xlsx` | one sheet per string |
| Garmin Xero C1 Pro, over USB | `:garmin_fit` | one `.fit` file per string |
| LabRadar LX | `:labradar_series_csv` | a series CSV, or the zip holding them |
| LabRadar V1 | `:labradar_v1_csv` | `SRxxxx Report.csv` |
| MagnetoSpeed V3 | `:magnetospeed_csv` | `LOG.CSV`, many strings, no dates |
| ShotMarker | `:shotmarker_csv` | `SM_shotslog` CSV, many strings, speeds at the target |
| Two-Box Chrono | `:two_box_csv` | one speed per line, no dates |
| Athlon Rangecraft | `:athlon_rangecraft_xlsx` | one sheet per string |

Velocities always come back in fps; exports in m/s are converted.

An app accepts every format unless it passes the ones it wants: `formats: [:garmin_shotview_csv]`.

## What comes back

- **Result:** `format`, `parser_version`, `strings` and `file_sha256`.
- **String:** `started_at` (nil when the file has no date), `notes`, `shots`, `device_id`, `conditions`,
  `velocity_location` (`:muzzle` or `:target`) and `fingerprint`, which is the same for the same string in
  another file.
- **Shot:** `number`, `velocity_fps`, `recorded_at`, `clean_bore`, `cold_bore`, `notes`, `original_value`,
  `original_unit` (`"fps"` or `"m/s"`) and `excluded`, for a shot the file itself doesn't count.

## Time zones

Most exports hold wall-clock times with no zone (Garmin's `.fit` files are the exception), so pass the shooter's as `time_zone:`. It can be an
`ActiveSupport::TimeZone`, a `TZInfo::Timezone`, or an identifier such as `"America/New_York"`.
An identifier needs the `tzinfo` gem to be loaded already, as it is in any Rails app; this gem does
not depend on it. The default is UTC.

## Errors

- `ChronoImport::UnsupportedFormatError`: no parser recognizes the file.
- `ChronoImport::ParseError`: the format was recognized but the file couldn't be read.
- `ChronoImport::LimitExceededError`: the file is over one of the `ChronoImport::Limits`. It is a
  `ParseError`, so rescuing that covers both.

## Sample exports for app tests

The real exports in `test/fixtures/files/third_party/` are available to the apps' own tests. Load them
only there; `require "chrono_import"` doesn't.

```ruby
require "chrono_import/fixtures"

ChronoImport::Fixtures.devices                  # ["athlon-rangecraft", "garmin-xero-c1", ...]
ChronoImport::Fixtures.all("garmin-xero-c1")    # absolute paths, sorted
ChronoImport::Fixtures.path("garmin-xero-c1/Shotview_i.csv")

ChronoImport::Fixtures.each do |path|
  # upload it and check what the app does
end
```

This works when the gem is installed from git, because Bundler checks out the whole repository. A built
gem ships only `lib/`, so there these methods raise `ChronoImport::Fixtures::Unavailable`.

The parser reads every sample but the LabRadar V1's per-shot `Track.csv`. `NOTICE.md` in that folder credits their
authors, and `SOURCES.md` describes each layout.

## Development

```sh
bundle install
bundle exec rake test
```

`test/fixtures/files/third_party/SOURCES.md` lists where each sample export came from. Hand-made
edge-case data is built inline in the tests, never saved as if it were a real export.

## Releasing

1. Bump `ChronoImport::VERSION` and add a `CHANGELOG.md` entry.
2. Tag `vX.Y.Z` and push the tag.
3. Bump the tag in each app's Gemfile.
