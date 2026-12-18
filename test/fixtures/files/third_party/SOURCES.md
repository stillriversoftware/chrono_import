# Chronograph export samples: sources and layouts

Collected 2026-12-18 from public GitHub repositories (downloaded through raw.githubusercontent.com).
Every file is byte-for-byte as published; none was edited or generated. Commit SHAs were checked by
re-downloading at that SHA and comparing bytes, except where noted.

License summary: every file here is MIT licensed by its source repository.

---

## LabRadar V1 (original Doppler unit), SD card

| File | Source | Commit | License |
|---|---|---|---|
| `labradar-v1/SR0003 Report.csv` | https://github.com/ammolytics/experiments, `chronograph-comparison/data/2019-06-24/labradar/SR0003/SR0003 Report.csv` | 865787fabdcc52917092be52f623c59652406ca2 | MIT |
| `labradar-v1/SR0004 Report.csv` | same repo, `.../labradar/SR0004/SR0004 Report.csv` | same | MIT |
| `labradar-v1/Shot0001 Track.csv` | same repo, `.../labradar/SR0003/TRK/Shot0001 Track.csv` | same | MIT |

Layout (Report): `;`-delimited, CRLF, first line `sep=;`. Header block of `Key;Value;Unit;` lines (Device ID,
Series No, Total number of shots, Units velocity/distances/kinetic energy/weight, Stats - Average/Highest/
Lowest/Ext. Spread/Std. Dev) then the table `Shot ID;V0;V1;V2;V3;V5;V10;Ke0;...;Ke10;PF1;Proj. Weight;Date;Time`.
fps / yd / ft-lbf / grain here. Date `MM-DD-YYYY`, time `HH:MM:SS`, every data row ends with a trailing `;`.
Quirks: header lines are padded with NUL bytes (`\0`) at the start and before trailing spaces, so `file`
calls it "data" (strip NULs and trim). Velocities in the table are rounded to integers while stats have 2
decimals. Shot IDs have gaps (SR0003 skips 0013-0020) because deleted shots are not renumbered. V-column
distances (1,2,3,5,10) are user-set and vary between series. SR0004 has a large spread (324 fps).
Track file: one per shot, `sep=;`, small header (Device ID, Series No, Shot No), then `Time (s);Vel (fps);Dist (yd);SNR`, first row SNR is `-`. No NUL padding.

LabRadar app export: no public sample found.

---

## MagnetoSpeed V3 (SD card LOG.CSV)

| File | Source | Commit | License |
|---|---|---|---|
| `magnetospeed/LOG.CSV` | https://github.com/ammolytics/experiments, `chronograph-comparison/data/2019-06-24/magnetospeed/LOG.CSV` | 865787fabdcc52917092be52f623c59652406ca2 | MIT |
| `magnetospeed/20190624.CSV` | same repo, `.../magnetospeed/20190624.CSV` | same | MIT |

Layout: comma-delimited, CRLF, ASCII, many series per file. Each block: `Series, 1, Shots:,10`, then
`Min,...,Max,...`, `Avg,...,S-D,...`, `ES ,...`, a blank line, `Series,Shot,Speed`, one row per shot
`" 1, 1, 2725, ft/s   "` (series, shot, speed, unit), ending with `----,----,----,----`.
Quirks: fields are space-padded (leading and trailing) and the unit sits in every shot row. LOG.CSV holds
51 series, and the series numbers restart (1-33, then 1-18), so the series number is not a unique key.
`20190624.CSV` is exactly the last 103 lines of LOG.CSV (series 15-18), apparently a user-made excerpt.
No dates or times anywhere.

MagnetoSpeed XFR app export (has `Synced on:` and `Notes` lines, shots as `1, 2721, ft/s`, according to
ChronoPlotter's and ballistics-calculator's parser comments): no public sample file found.

---

## Garmin Xero C1 Pro

| File | Source | Commit | License |
|---|---|---|---|
| `garmin-xero-c1/06-18-2024_15-47-11.fit` | https://github.com/useyournose/xeroconv, `src/_tests/assets/06-18-2024_15-47-11.fit` | fb8d6507eb68aee3974eb390b0aae4d8bc2c0df4 | MIT |
| `garmin-xero-c1/06-18-2024_15-56-35.fit` | same, `src/_tests/assets/06-18-2024_15-56-35.fit` | same | MIT |
| `garmin-xero-c1/08-10-2026_10-44-31.fit` | same, `src/_tests/assets/08-10-2026_10-44-31.fit` | same | MIT |
| `garmin-xero-c1/Shotview_a.csv` | same, `src/_tests/assets/Shotview_a.csv` | same | MIT |

FIT layout: binary FIT, 14-byte header, little-endian. Messages: file_id (manufacturer 1 = Garmin, product
4053), file_creator, device_info, then global message 387 (chrono shot session: min/max/avg speed, shot count,
projectile type...) and one global message 388 per shot (fields: 253 timestamp, 0 shot_speed in mm/s, i.e.
265391 = 265.391 m/s, 1 shot_num). 10, 22 and 5 shots. Profile versions differ (21.114 vs 21.147); the
newer file's session message has an extra field 6, so don't hard-code the field list. Speeds are always metric.
Shotview_a.csv: German-language ShotView CSV. Line 1 is the session title (`Marlin,.357, 15,3grs W296, 158,0 gr`,
which itself contains commas); the UTF-8 BOM sits at the start of line 2 before `#`. Decimal commas,
quoted (`"488,3"`), LF endings, `-` separator row, then German footer labels (STANDARDABWEICHUNG, STREUUNG).

Newer model: Garmin released the Xero C2 (on sale 23 January 2026, $699.99; also works with ShotView and
Garmin smartwatches / Applied Ballistics). No review or press release I found says whether it exposes FIT
files over USB like the C1, and no C2 export sample was found.

---

## Other: Autotrickler Two-Box Chrono

| File | Source | Commit | License |
|---|---|---|---|
| `twobox-chrono/20190624.csv` | https://github.com/ammolytics/experiments, `chronograph-comparison/data/2019-06-24/twobox/20190624.csv` | 865787fabdcc52917092be52f623c59652406ca2 | MIT |

Layout: no header, one integer velocity per line (fps implied), LF, 75 shots, no series breaks. Same session as
the LabRadar and MagnetoSpeed files above (ammolytics chronograph comparison, 2019-06-24), so all three can be
cross-checked.

---

## Not found
- LabRadar app export, MagnetoSpeed XFR app export, Garmin Xero C2.
- Caldwell (Ballistic Precision / VelociRadar app), Competition Electronics ProChrono, FX True Ball / Pocket Chrono:
  no public export files found. ChronoPlotter (MIT) parses ProChrono CSV but ships no sample.
