# Alaska state house district shapes, so Alaska can be drawn on the map.
#
# Run from the repo root on a computer that can reach census.gov:
#   Rscript data-raw/05_alaska_districts.R
# Source: Census TIGERweb, State Legislative Districts - Lower (2024 vintage),
# which is the 2022 Alaska Redistricting Board plan used in 2022, 2024 and
# 2026. Districts get the same ids as the panel ("AK-HD01" ... "AK-HD40").
# Output: app/data/ak_districts.rds (same columns as app/data/counties.rds)

suppressPackageStartupMessages({ library(sf); library(dplyr) })
sf_use_s2(FALSE)

url <- paste0(
  "https://tigerweb.geo.census.gov/arcgis/rest/services/TIGERweb/Legislative/MapServer/6/query",
  "?where=STATE%3D%2702%27&outFields=SLDL,NAME&returnGeometry=true&outSR=4326",
  "&maxAllowableOffset=0.002&geometryPrecision=4&f=geojson")
ak <- read_sf(url)
stopifnot(nrow(ak) == 40)

ak <- ak |>
  transmute(fips = sprintf("AK-HD%02d", as.integer(SLDL)), state_fips = "02",
            name = paste("House District", as.integer(SLDL)), state = "AK", in_race = TRUE) |>
  st_shift_longitude() |>                     # the Aleutians cross 180: draw them west of the
  (\(x) { st_geometry(x) <- st_geometry(x) - c(360, 0); st_crs(x) <- 4326; x })() |>   # mainland
  st_make_valid() |>
  arrange(fips)

panel <- readRDS("app/data/panel.rds")
stopifnot(setequal(ak$fips, panel$fips[panel$state == "AK"]))

saveRDS(ak, "app/data/ak_districts.rds")
cat(sprintf("ak_districts.rds: %d districts, %.2f MB in memory\n", nrow(ak), as.numeric(object.size(ak)) / 1e6))
