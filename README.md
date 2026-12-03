# County-level shifts in the 2026 U.S. Senate races

Final project for the GWU data visualization course: a Shiny app that maps how
each county moved in the 2026 Senate races compared with the last race for the
same seat and with the 2024 presidential vote. It will be published on Posit
Connect Cloud.

## Layout

| Path | What it holds |
| --- | --- |
| `app/` | The Shiny app and the processed files it reads (see `app/README.md`) |
| `data-raw/` | Build scripts that turn the raw data into the app's files, plus the seat map and crosswalks |
| `data/2026_senate/<STATE>/` | Raw 2026 Senate results per state, as downloaded or transcribed |
| `data/2026_senate/_medsl_2026_official/`, `_thirdparty_usavote/` | Multi-state 2026 sources |
| `data/2026_senate/combined/` | **Built outputs**: `senate_2026_county_long.csv` (one row per county and candidate) and `senate_2026_county_summary.csv` (one row per county, with D/R/main-independent/other votes and two-party share) |
| `data/national/` | Baselines: Heideman county results 1990-2024 (Senate and president), the pushbuild 2026 snapshot, OpenElections 2026 county files |
| `scripts/build_combined.py` | Rebuilds the combined files from the raw state files |
| `research/` | Per-state source table and the list of missing counties |
| `proposal/` | Quarto project proposal |

## Rebuilding the data

All joins and calculations happen ahead of time, so the app only filters and
draws. From the repo root:

1. `python scripts/build_combined.py` rebuilds the combined 2026 county files
   (needs pandas and openpyxl).
2. `python data-raw/00_medsl_2024_extracts.py` (only if the crosswalks change)
   rebuilds `data-raw/crosswalks/` from MIT Election Lab 2024 precinct files:
   Massachusetts town-to-county and Alaska 2024 president by house district.
3. `Rscript data-raw/04_demographics.R` (on a computer that can reach
   census.gov) writes `data-raw/demographics.csv` from the 2020-2024 CVAP file
   and, with a `CENSUS_API_KEY`, ACS college and income.
4. `Rscript data-raw/02_build_panel.R` writes `app/data/panel.rds` and
   `app/data/build_info.csv`, and stops if any county lacks a baseline or the
   vote totals don't match the combined file.
5. `Rscript data-raw/03_shapes.R` writes the simplified county and state shapes.

`data-raw/seat_map.csv` names each 2026 contest's baseline: the 2020 race for
the class 2 seats, and 2022 for the Florida and Ohio specials. The Alabama step expects the county `.xls` files from
`data/2026_senate/AL/*.zip` unzipped into `$AL_XLS_DIR/al/` (default `tmp/al/`).

## Sources

- 2026 results: state election offices (official and uncertified files), MIT
  Election Data and Science Lab 2026 precinct data, OpenElections, the
  `pushbuild/us-2026-election-results` election-night snapshot, and
  `Johnesco/usavote` state feeds. Each county row records its `source` and
  `source_type`; `research/senate_2026_county_sources.md` lists them by state.
- Baselines: `pmheideman/us-county-election-results` v1.0.0 (Senate 1990-2024,
  president 1992-2024, with FIPS codes).

## Coverage caveats

- 35 states and 2,744 county-level units. Alaska is reported by House district,
  and Massachusetts and Rhode Island include town-level rows.
- **Illinois is partial**: 24 of 102 counties.
- **Texas and Ohio are still unofficial** (pushbuild election-night snapshot).
  Georgia, Kansas, New Mexico and Virginia come from unofficial state feeds.
- Mississippi comes from OpenElections files built from scanned county PDFs.
- Many states were uncertified when the data was pulled (early December 2026);
  check `source_type` before treating a county as final.
- In Idaho, Nebraska, South Dakota and Montana the main challenger was an
  independent (`party_group` `IND_MAIN`), not a Democrat.
- `research/missing_counties_2026_senate.csv` lists counties still missing.
- Arkansas had no Democrat in 2020, so it has no Senate-baseline shift; the app
  points to the 2024 president comparison instead.
- Alaska has no counties. Its 2026 results and the 2024 president baseline are
  both by state house district (same 2022 map), so Alaska appears in the
  scatter plots and table but not on the county map.
