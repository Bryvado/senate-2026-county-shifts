# County demographics for the Demographics tab.
#
# Run from the repo root on a computer that can reach census.gov (the cloud
# build cannot):   Rscript data-raw/04_demographics.R
# then rebuild the panel:   Rscript data-raw/02_build_panel.R
#
# Race and ethnicity: Census 2020-2024 CVAP special tabulation (ACS 5-year),
# county file plus state house districts for Alaska. Shares are of citizens of
# voting age (CVAP). No API key needed.
# College degree share and median household income: ACS 2020-2024 5-year via
# tidycensus. These need a free key in CENSUS_API_KEY; without one they are
# left empty and the app hides them.
# Output: data-raw/demographics.csv (fips, hisp_cvap, black_cvap, white_cvap,
#         college, income, rural)

suppressPackageStartupMessages({ library(dplyr); library(readr); library(tidyr) })

zip_url <- "https://www2.census.gov/programs-surveys/decennial/rdo/datasets/2024/2024-cvap/CVAP_2020-2024_ACS_csv_files.zip"
dir.create("tmp", showWarnings = FALSE)
zip <- "tmp/cvap_2020_2024.zip"
if (!file.exists(zip)) {
  options(timeout = 600)
  download.file(zip_url, zip, mode = "wb")   # 56 MB
}

# lnnumber 1 = total, 13 = Hispanic or Latino, 5 = Black alone (not Hispanic),
# 7 = White alone (not Hispanic)
read_cvap <- function(file) {
  read_csv(unz(zip, file), show_col_types = FALSE,
           col_select = c(geoid, lnnumber, cvap_est)) |>
    filter(lnnumber %in% c(1, 5, 7, 13)) |>
    mutate(grp = c(`1` = "tot", `5` = "black", `7` = "white", `13` = "hisp")[as.character(lnnumber)]) |>
    select(-lnnumber) |>
    pivot_wider(names_from = grp, values_from = cvap_est)
}

county <- read_cvap("County.csv") |>
  mutate(fips = substr(geoid, 10, 14))
ak_hd <- read_cvap("SLDLC.csv") |>
  filter(startsWith(geoid, "620L900US02")) |>
  mutate(fips = sprintf("AK-HD%02d", as.integer(substr(geoid, 12, 14))))

demo <- bind_rows(county, ak_hd) |>
  transmute(fips,
            hisp_cvap = round(100 * hisp / tot, 1),
            black_cvap = round(100 * black / tot, 1),
            white_cvap = round(100 * white / tot, 1))
# Oglala Lakota SD: the results files still use its old code
demo$fips[demo$fips == "46102"] <- "46113"

if (nzchar(Sys.getenv("CENSUS_API_KEY")) && requireNamespace("tidycensus", quietly = TRUE)) {
  acs <- tidycensus::get_acs(
    geography = "county", year = 2024, survey = "acs5", output = "wide",
    variables = c(edu_tot = "B15003_001", ba = "B15003_022", ma = "B15003_023",
                  prof = "B15003_024", phd = "B15003_025", income = "B19013_001")) |>
    transmute(fips = GEOID,
              college = round(100 * (baE + maE + profE + phdE) / edu_totE, 1),
              income = incomeE)
  acs$fips[acs$fips == "46102"] <- "46113"
  demo <- left_join(demo, acs, by = "fips")
} else {
  message("No CENSUS_API_KEY: college and income left empty")
  demo$college <- NA_real_; demo$income <- NA_real_
}
demo$rural <- NA_real_   # placeholder: 2020 Census urban/rural county file

write_csv(demo, "data-raw/demographics.csv")
cat(sprintf("demographics.csv: %d rows\n", nrow(demo)))
