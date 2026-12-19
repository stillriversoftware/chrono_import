# Changelog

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
