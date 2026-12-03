# Shiny app

`app.R` is the whole app. It reads four prebuilt files from `data/` and only
filters and draws:

| File | Built by | What it holds |
| --- | --- | --- |
| `data/panel.rds` | `data-raw/02_build_panel.R` | One row per county (Alaska: per house district) in a 2026 Senate race, with both baselines side by side |
| `data/counties.rds`, `data/states.rds` | `data-raw/03_shapes.R` | Simplified county polygons and state outlines |
| `data/build_info.csv` | `data-raw/02_build_panel.R` | Per-state units, votes, source and status for the Sources tab |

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
