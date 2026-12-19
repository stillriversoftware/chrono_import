# Changelog

## 0.1.3

- Fixed: a Garmin ShotView CSV was refused if its session had been renamed, because the parser looked for
  ShotView's default title. The title is now ignored.
- Fixed: newer ShotView exports, with a `Speed (FPS)` header and thousands separators (`"1,369.8"`),
  weren't read.
- Fixed: an empty shot note in an older ShotView export was read as a pair of quotes.
- Added: ShotView exports in m/s, converted to fps, and German ones.
- Changed: a ShotView date that can only be partly read is now a `ParseError`. The missing parts used to
  be filled in from today.

## 0.1.2

- Added `ChronoImport::Fixtures` (`require "chrono_import/fixtures"`), so the apps' tests can use this
  repository's sample exports without copying them.
- Added 15 real sample exports from Garmin ShotView, Garmin FIT, Athlon Rangecraft and ShotMarker.
  Shooters' names were removed from the ShotMarker ones. No parser changes.

## 0.1.1

- Fixed: a Garmin ShotView string was dated midnight in the current year, whatever the file said. It
  now gets the date, year and time in the file, and so do its shots.

## 0.1.0

- Extracted from HandloaderPro with no change in behavior: the Garmin ShotView CSV and LabRadar LX
  series CSV/zip parsers, the import limits, and the string statistics.
