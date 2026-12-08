# Shiny app

`app.R` is the whole app, on one fixed screen with no tabs, no scrolling and no
explanatory text (each chart's (i) opens how to read it): the states chart takes
30% of the width; the county map (Shift arrows or vs. state) takes the rest of
the top 58%; R-squared by county trait and margin by Hispanic share (both in
`R/story.R`) split the bottom. State, Compare with and Filters drive
every chart; a state too small for the two lower charts keeps them national.
Sources opens the notes and per-state source table. The address bar keeps the
current settings, so any view can be linked.

The app reads four prebuilt files from `data/` and only
filters and draws:

| File | Built by | What it holds |
| --- | --- | --- |
| `data/panel.rds` | `data-raw/02_build_panel.R` | One row per county (Alaska: per house district) in a 2026 Senate race, with both baselines side by side |
| `data/counties.rds`, `data/states.rds` | `data-raw/03_shapes.R` | Simplified county polygons and state outlines |
| `data/build_info.csv` | `data-raw/02_build_panel.R` | Per-state units, votes, source and status for the Sources window |

`R/theme_rwb.R` carries the Election Plot Theme design system (palette, shift,
margin and metric ramps, 98th-percentile clipping, `R+20 / D+20` labels) into
leaflet, plotly and bslib. `www/app.css` holds the same tokens for the page.
`www/restyle.js` recolors the county polygons in place when an input changes,
so the 2,900 shapes are drawn once.

## Run locally

```r
install.packages(c("shiny", "bslib", "leaflet", "plotly", "DT", "dplyr", "sf"))
shiny::runApp("app")
```

## Deploy to Posit Connect Cloud

Connect Cloud deploys this folder from GitHub and needs `manifest.json` here.
Regenerate it on your own computer after installing the packages above, so it
pins current CRAN versions:

```r
rsconnect::writeManifest("app")
```

Then in Connect Cloud: Publish, Shiny, pick this repository, branch `main`,
and `app/app.R` as the primary file.

## Basemap and the CARTO key

The map draws CARTO raster basemaps, fixed to Positron with no labels. To use
another style, change `BASEMAP` in `app.R` to any id in `BASEMAPS`
(`R/helpers.R`): Positron or Voyager, each with no labels or with place labels
drawn on top of the counties, or `none`.

The app reads the key from the `CARTO` environment variable. In Connect Cloud,
set it under the content's Settings, Variables, and never commit it. Without the
variable (for example a local run) the map still works, but CARTO stamps an
"API key required" watermark on the tiles. To test locally with the key:

```r
Sys.setenv(CARTO = "your-key"); shiny::runApp("app")
```

Raster tiles are fetched by the browser, so the key is visible in each tile URL
to anyone who opens the app. Use a key made only for this app, and restrict it
to the app's domain in CARTO if your plan allows that.
