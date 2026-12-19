# Chronograph export samples: sources and layouts

Collected 2026-12-18 from public GitHub repositories (downloaded through raw.githubusercontent.com).
Every file is byte-for-byte as published, except the three ShotMarker files, where shooters' names were
replaced (see that section). None was generated. Commit SHAs were checked by re-downloading at that SHA
and comparing bytes, except where noted.

License summary: every file here is used under the MIT license. `NOTICE.md` credits each source, and
`licenses/` holds each repository's license file. Nothing GPL or unlicensed belongs in this folder.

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
decimals. Shot IDs have gaps when a shot was deleted, because the rest are not renumbered (neither of these files
has one). V-column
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
| `garmin-xero-c1/06-18-2024_15-50-06.fit` | same, `src/_tests/assets/06-18-2024_15-50-06.fit` | same | MIT |
| `garmin-xero-c1/Shotview_i.csv` | same, `src/_tests/assets/Shotview_i.csv` | same | MIT |
| `garmin-xero-c1/Shotview_i_de.csv` | same, `src/_tests/assets/Shotview_i_de.csv` | same | MIT |
| `garmin-xero-c1/Hornady_VMAX_64gr__2024-10-04_18-41-13.csv` | same, `src/_tests/assets/Hornady_VMAX_64gr__2024-10-04_18-41-13.csv` | same | MIT |
| `garmin-xero-c1/Shotview_i.xlsx` | same, `src/_tests/assets/Shotview_i.xlsx` | same | MIT |
| `garmin-xero-c1/Shotview_i_de.xlsx` | same, `src/_tests/assets/Shotview_i_de.xlsx` | same | MIT |
| `garmin-xero-c1/xero-import.csv` | https://github.com/juhakaarlas/XeroToGRT, `XeroChronoImporter.Tests/TestData/xero-import.csv` | c7df0e1ffcd3743750facf9df3e6ee87ebe8038a | MIT |
| `garmin-xero-c1/CZ457_2026-07-05_13-30-54.csv` | https://github.com/topgenorth/MyLittleRangeBook, `data/sample-shotview-csv-files/CZ457_2026-07-05_13-30-54.csv` | 2d873a270c40eec03cdb9feaa8252f68e33f4bff | MIT |
| `garmin-xero-c1/Tikka_T3_CTR_178gr__2026-09-01_10-44-40.csv` | same, `data/sample-shotview-csv-files/Tikka_T3_CTR_178gr__2026-09-01_10-44-40.csv` | same | MIT |
| `garmin-xero-c1/Phoenix_Indoor_range_2026-05-05_14-45-28.csv` | same, `data/sample-shotview-csv-files/Phoenix_Indoor_range_2026-05-05_14-45-28.csv` | same | MIT |
| `garmin-xero-c1/Phoenix_Indoor_range_2026-05-05_15-14-49.csv` | same, `data/sample-shotview-csv-files/Phoenix_Indoor_range_2026-05-05_15-14-49.csv` | same | MIT |

FIT layout: binary FIT, 14-byte header, little-endian. Messages: file_id (manufacturer 1 = Garmin, product
4053), file_creator, device_info, then global message 387 (chrono shot session: min/max/avg speed, shot count,
projectile type...) and one global message 388 per shot (fields: 253 timestamp, 0 shot_speed in mm/s, i.e.
265391 = 265.391 m/s, 1 shot_num). In table order: 10, 22, 5 and 15 shots. Profile versions differ (21.114 vs 21.147); the
newer file's session message has an extra field 6, so don't hard-code the field list. Speeds are always metric.
Shotview_a.csv: German-language ShotView CSV. Line 1 is the session title (`Marlin,.357, 15,3grs W296, 158,0 gr`,
which itself contains commas); the UTF-8 BOM sits at the start of line 2 before `#`. Decimal commas,
quoted (`"488,3"`), LF endings, `-` separator row, then German footer labels (STANDARDABWEICHUNG, STREUUNG).

ShotView CSV comes in two generations. Both put the session title on line 1, the header on line 2, then
shots, a `-` row, the summary, another `-` row and the date. All samples have LF endings.

| | Old | New (2025 on) |
|---|---|---|
| Samples | `Shotview_i.csv`, `Shotview_i_de.csv`, `xero-import.csv` | `Shotview_a.csv`, `Hornady_VMAX_...`, `CZ457_...`, `Tikka_T3_...`, `Phoenix_...` |
| Title | quoted: `"105 hybrid 31.0gt"` | not quoted, even when it contains commas |
| Header | UPPERCASE: `#,SPEED (FPS),...` | Title Case: `#,Speed (FPS),...` |
| Shot rows | padded with `, `: `1, 2808.2, 13.9, , , ...` | no padding, and quoted when a value contains a comma |
| BOM | start of the file, and a stray one at the very end (not in `xero-import.csv`) | before `#` on line 2, and at the start of the file in the English samples |
| Date row | `DATE, "April 6, 2024 at 1:36 PM"` | `Date,"JULY 05, 2026 13:30"` |

The generation follows when the file was exported, not when the shots were fired: the Hornady file is the
new layout but holds an October 2024 session.

Locale traps:
- A narrow no-break space (U+202F) before AM/PM, in `Shotview_i.csv` and `Shotview_i.xlsx`.
- Finnish dotted times in `xero-import.csv`: `18.19.39`, and `12. May 2024 at 18.19` in the date row.
- Quoted decimal commas in the new German files (`"696,7"`). The old German file uses points (`924.3`).
- Quoted thousands separators in the new English files: `"1,369.8"` is 1369.8 fps, not 1.
- German files mix languages: `AVERAGE SPEED` stays English next to `STANDARDABWEICHUNG`. Dates read
  `8. Februar 2025 um 10:08` (old) and `OKTOBER 04, 2024 18:41` (new).

ShotView XLSX: one sheet per session (14 in `Shotview_i.xlsx`, 2 in the German file), with the title in A1,
the header in row 2, then shots, a blank row, the summary and the date. Values are strings, and an empty
session note is written as `0.0`. Sheet names end in the session's start, like `108 eldm 06_Apr@13-52`.

Newer model: Garmin released the Xero C2 (on sale 23 January 2026, $699.99; also works with ShotView and
Garmin smartwatches / Applied Ballistics). No review or press release I found says whether it exposes FIT
files over USB like the C1, and no C2 export sample was found.

---

## Athlon Rangecraft Velocity Pro (Athlon Ballistics app, Excel export)

| File | Source | Commit | License |
|---|---|---|---|
| `athlon-rangecraft/rangecraft_de.xlsx` | https://github.com/useyournose/xeroconv, `src/_tests/assets/rangecraft_de.xlsx` | fb8d6507eb68aee3974eb390b0aae4d8bc2c0df4 | MIT |

krzysztofgw-pl/ballistics-calculator (GPL-3.0) has a byte-identical copy. This one comes from the MIT source.

Layout: XLSX, 7 worksheets, one per session, sheet names are timestamps `yyMMddHHmmssSSS` (e.g. `251108092125877`).
Each sheet has a mostly empty profile block in column A (Cartridge, Zero, BC, Rifle, Weather...), then rows 29-36
summary label/value pairs with units in the string (`778.6 MPS`, `178.0 gr`, `3496.4 J`, `454.7 KGR-FT/S`),
then the table at row 39: `SHOT # | SPEED (MPS) | DEV/AVG (MPS) | KE (J) | POWER FACTOR | TIME | CLEAN BORE | COLD BORE | SHOT NOTES`.
Quirks: all values are stored as strings (shared strings), not numbers. Time is `9:25 AM` with no date;
the date is only in the sheet name. Units here are m/s. Labels are English despite the file's name. Each
sheet embeds a PNG chart.

---

## ShotMarker (SM_shotslog export)

| File | Source | Commit | License |
|---|---|---|---|
| `shotmarker/SM_shotslog_Jan_07.csv` | https://github.com/jhelwig/psychic-potato, `lib/shotmarker-csv-parser/example-files/SM_shotslog_Jan_07.csv` | branch `main`, at bf950cbcb2482ca5ab5079523839a4238f9c5825 when downloaded | MIT (or Apache-2.0) |
| `shotmarker/SM_shotslog_Jan_14.csv` | same, `.../SM_shotslog_Jan_14.csv` | same | same |
| `shotmarker/SM_shotslog_Jan_19.csv` | https://github.com/ammolytics/experiments, `bullet-sorting/data/2019-01-19/SM_shotslog_Jan_19.csv` | 865787fabdcc52917092be52f623c59652406ca2 | MIT |

**Edited:** the string names were shooters' names, so each one was replaced with "String 1", "String 2" and so
on, in file order. No other byte was changed.

Layout: comma-delimited, preamble `ShotMarker Archived Data (generated Jan 07 2025)` and `Exported 53 strings ...`.
Many strings per file (53, 61 and 2), each starts with a line `date,string name,target/rifle,distance,score` then a header row
`,time,id,tags,score,x (mm),y (mm),x (inch),y (inch),x (moa),y (moa),x (mil),y (mil),v (m/s),v (fps),yaw (deg), pitch (deg),quality`.
Every row starts with an empty field and ends with an extra trailing comma (19 fields on data rows vs 18 header
names). Time is 12-hour `6:57:23 pm`, no date on shot rows. Velocity in both m/s and fps (at the target).
Shot ids: `S1` sighters, `1..n` record shots, `(S1+)`, `(14-15)` and the like hidden shots tagged `hidden`,
`warning-angle` or both. Most strings end with `avg:` and `SD:` rows, which have no time. Those averages cover
the record shots only.
Quirks: 2025 files use LF, the 2019 file uses CRLF; the 2019 file has the `quality` column filled, 2025 mostly
empty. Header has a space in `, pitch (deg)`.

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
- A second search found no files for the LabRadar LX or its app, the MagnetoSpeed XFR app, the Garmin Xero C2
  (its sessions export through ShotView), Caldwell, ProChrono, FX or Kestrel.

## Left out on purpose
- ChamberSim-Reloaded's ShotView XLSX: GPL-3.0.
- Garmin CSVs from xero-c1-cvs-parse, danetomseth/reloading, MatchBallistics and cody0303/reloading-app: those
  repositories have no license.
- ChamberSim's `garmin-xero.csv`: made by hand, not a real export.
