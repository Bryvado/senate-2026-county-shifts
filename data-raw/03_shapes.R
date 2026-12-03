# Simplified county and state shapes for the leaflet map.
#
# Run from the repo root:  Rscript data-raw/03_shapes.R
# Source: Census 2010 county boundaries as GeoJSON from plotly/datasets
# (github.com/plotly/datasets, geojson-counties-fips.json), recoded to current
# FIPS where counties were renamed. Census servers are not reachable from the
# cloud build, so tigris is optional: set USE_TIGRIS=1 on a machine that can
# reach census.gov to use tigris::counties(cb = TRUE, resolution = "20m").
# Output: app/data/counties.rds, app/data/states.rds

suppressPackageStartupMessages({ library(sf); library(dplyr) })
sf_use_s2(FALSE)

panel <- readRDS("app/data/panel.rds")
race_states <- unique(panel$state)

if (Sys.getenv("USE_TIGRIS") == "1") {
  cty <- tigris::counties(cb = TRUE, resolution = "20m", year = 2024) |>
    transmute(fips = GEOID, name = NAME, state_fips = STATEFP)
} else {
  url <- "https://raw.githubusercontent.com/plotly/datasets/master/geojson-counties-fips.json"
  cty <- read_sf(url) |>
    transmute(fips = id, name = NAME, state_fips = STATE)
  # Bedford city VA (51515) merged into Bedford County (51019) in 2013.
  # Oglala Lakota SD stays on its old code 46113, as in the results files.
  cty$fips[cty$fips == "51515"] <- "51019"
  cty <- cty |> group_by(fips, state_fips) |> summarise(name = first(name), .groups = "drop")
}

st_po <- c("01"="AL","02"="AK","04"="AZ","05"="AR","06"="CA","08"="CO","09"="CT","10"="DE",
           "11"="DC","12"="FL","13"="GA","15"="HI","16"="ID","17"="IL","18"="IN","19"="IA",
           "20"="KS","21"="KY","22"="LA","23"="ME","24"="MD","25"="MA","26"="MI","27"="MN",
           "28"="MS","29"="MO","30"="MT","31"="NE","32"="NV","33"="NH","34"="NJ","35"="NM",
           "36"="NY","37"="NC","38"="ND","39"="OH","40"="OK","41"="OR","42"="PA","44"="RI",
           "45"="SC","46"="SD","47"="TN","48"="TX","49"="UT","50"="VT","51"="VA","53"="WA",
           "54"="WV","55"="WI","56"="WY","72"="PR")
if (Sys.getenv("USE_TIGRIS") == "1") cty$fips[cty$fips == "46102"] <- "46113"
cty <- cty |>
  mutate(state = unname(st_po[state_fips])) |>
  filter(!is.na(state), state != "PR") |>
  st_transform(4326)

# Make Aleutian polygons that cross the antimeridian draw on the left
cty <- st_wrap_dateline(cty, options = c("WRAPDATELINE=YES", "DATELINEOFFSET=180"))

# State outlines from the unsimplified counties, which share exact edges,
# then simplified on their own so no county slivers show as stray lines
states <- cty |>
  st_transform(5070) |>
  group_by(state) |>
  summarise(.groups = "drop") |>
  st_simplify(dTolerance = 800, preserveTopology = TRUE) |>
  st_transform(4326) |>
  st_cast("MULTIPOLYGON") |>
  st_boundary()

cty <- st_simplify(st_transform(cty, 5070), dTolerance = 400, preserveTopology = TRUE) |>
  st_transform(4326) |>
  st_make_valid()
cty$geometry <- st_set_precision(cty$geometry, 1e4) |> st_make_valid()
cty$in_race <- cty$state %in% race_states

states$in_race <- states$state %in% race_states

saveRDS(cty, "app/data/counties.rds")
saveRDS(states, "app/data/states.rds")
cat(sprintf("counties.rds: %d shapes, %.1f MB in memory\n", nrow(cty),
            as.numeric(object.size(cty)) / 1e6))
