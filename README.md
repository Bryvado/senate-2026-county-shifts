# County-level shifts in the 2026 U.S. Senate races

Final project for the GWU data visualization course: a Shiny app that maps how
each county moved in the 2026 Senate races compared with the last race for the
same seat and with the 2024 presidential vote. It will be published on Posit
Connect Cloud.

## Layout

| Path | What it holds |
| --- | --- |
| `app/` | The Shiny app (to come) |
| `data/2026_senate/<STATE>/` | Raw 2026 Senate results per state, as downloaded or transcribed |
| `data/2026_senate/_medsl_2026_official/`, `_thirdparty_usavote/` | Multi-state 2026 sources |
| `data/2026_senate/combined/` | **Built outputs**: `senate_2026_county_long.csv` (one row per county and candidate) and `senate_2026_county_summary.csv` (one row per county, with D/R/main-independent/other votes and two-party share) |
| `data/national/` | Baselines: Heideman county results 1990-2024 (Senate and president), the pushbuild 2026 snapshot, OpenElections 2026 county files |
| `scripts/build_combined.py` | Rebuilds the combined files from the raw state files |
| `research/` | Per-state source table and the list of missing counties |
| `proposal/` | Quarto project proposal |

Rebuild the combined files with `python scripts/build_combined.py` (needs
pandas and openpyxl). The Alabama step expects the county `.xls` files from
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
