# USDA Rural-Urban Continuum Codes (2023) for each county, for the urban-rural
# view on the Demographics tab.
#
# Run from the repo root on a computer that can reach ers.usda.gov:
#   Rscript data-raw/06_rucc.R
# then rerun data-raw/02_build_panel.R.
# Source: USDA Economic Research Service, Rural-Urban Continuum Codes 2023
# https://www.ers.usda.gov/data-products/rural-urban-continuum-codes
# Output: data-raw/rucc.csv (fips, rucc), 1 = metro of 1 million or more,
# 9 = rural, under 5,000 urban people, not next to a metro area.

suppressPackageStartupMessages({ library(readr); library(dplyr); library(tidyr) })

url <- "https://ers.usda.gov/sites/default/files/_laserfiche/DataFiles/53251/Ruralurbancontinuumcodes2023.csv"
raw <- read_csv(url, show_col_types = FALSE, locale = locale(encoding = "latin1"))
# The file is long: one row per county and attribute
rucc <- raw |>
  filter(Attribute == "RUCC_2023") |>
  transmute(fips = sprintf("%05d", as.integer(FIPS)), rucc = as.integer(Value)) |>
  filter(!is.na(rucc))
stopifnot(nrow(rucc) > 3000)
# Connecticut's 2023 file uses planning regions; the results use the old counties
write_csv(rucc, "data-raw/rucc.csv")
cat(sprintf("rucc.csv: %d counties\n", nrow(rucc)))
