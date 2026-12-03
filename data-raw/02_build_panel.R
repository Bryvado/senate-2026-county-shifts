# Build the county panel the app reads: one row per county (or Alaska house
# district) in a 2026 Senate race, with both baselines side by side.
#
# Run from the repo root:  Rscript data-raw/02_build_panel.R
# seat_map.csv also records each seat's status in the November general
# (open, incumbent ran, appointed incumbent ran) and the incumbent's party,
# from Ballotpedia's 2026 Senate overview. Open includes TX and LA, where the
# incumbent lost the primary.
# Inputs:  data/2026_senate/combined/senate_2026_county_summary.csv (from 01)
#          data/national/pmheideman_v1.0.0/{senate,president}_county_summary_*.csv
#          data-raw/seat_map.csv, data-raw/crosswalks/*.csv
#          data-raw/demographics.csv (optional, from 04_demographics.R)
# Output:  app/data/panel.rds, app/data/build_info.csv

suppressPackageStartupMessages({
  library(dplyr); library(readr); library(tidyr)
})

margin <- function(d, r, tot) ifelse(tot > 0, 100 * (d - r) / tot, NA_real_)
rshare <- function(r, tot) ifelse(tot > 0, 100 * r / tot, NA_real_)   # Republican share of all votes

seats <- read_csv("data-raw/seat_map.csv", show_col_types = FALSE)

raw <- read_csv("data/2026_senate/combined/senate_2026_county_summary.csv",
                col_types = cols(county_fips = "c", .default = "?"))

# --- Massachusetts towns roll up to counties -------------------------------
ma_x <- read_csv("data-raw/crosswalks/ma_town_county.csv", col_types = "ccc")
norm_town <- function(t) {
  t <- toupper(gsub(".", "", t, fixed = TRUE))
  t <- sub("^E ", "EAST ", t); t <- sub("^W ", "WEST ", t)
  t <- sub("^N ", "NORTH ", t); t <- sub("^S ", "SOUTH ", t)
  trimws(gsub("-", " ", t))
}
ma_x$key <- norm_town(ma_x$town)
ma <- raw |>
  filter(state == "MA") |>
  mutate(key = norm_town(county)) |>
  left_join(select(ma_x, key, fips = county_fips, cname = county_name), by = "key")
stopifnot(!anyNA(ma$fips))
ma <- ma |>
  group_by(state, county_fips = fips) |>
  summarise(county = tools::toTitleCase(tolower(first(cname))),
            across(c(dem_votes, rep_votes, ind_main_votes, other_votes, total_votes), sum),
            source = first(source), source_type = first(source_type), .groups = "drop")

# --- Alaska house districts get a synthetic id ------------------------------
ak <- raw |>
  filter(state == "AK", county != "House District 99") |>   # overseas ballots, no place
  mutate(district = as.integer(sub("\\D+", "", county)),
         county_fips = sprintf("AK-HD%02d", district))

counties26 <- raw |>
  filter(!state %in% c("MA", "AK"), !is.na(county_fips)) |>   # drops RI and ME overseas rows
  bind_rows(ma, select(ak, -district))

# --- 2026 margins ------------------------------------------------------------
p <- counties26 |>
  left_join(seats, by = "state") |>
  mutate(
    fips = county_fips,
    d26 = ifelse(challenger_type == "IND", ind_main_votes, dem_votes),
    r26 = rep_votes,
    tot26 = total_votes,
    oth26 = tot26 - d26 - r26,
    m26 = margin(d26, r26, tot26),
    tier = case_when(
      source_type %in% c("official_certified", "medsl_official") ~ "certified",
      grepl("^backup", source_type) ~ "backup",
      TRUE ~ "official"),
    unit = ifelse(state == "AK", "house district", "county"))

# --- Baseline 1: last regular race for this seat ---------------------------
sen <- read_csv("data/national/pmheideman_v1.0.0/senate_county_summary_1990_2024.csv",
                col_types = cols(county_fips = "c", state_fips = "c", .default = "?")) |>
  transmute(state = state_po, base_sen_year = year, fips = county_fips,
            m_sen = margin(dem_votes, rep_votes, total_votes), tot_sen = total_votes,
            rs_sen = rshare(rep_votes, total_votes),
            sen_one_party = grepl("one_party_race", quality_flag))
p <- left_join(p, sen, by = c("state", "base_sen_year", "fips"))

# --- Baseline 1b: Nebraska 2024 Senate, Osborn (I) vs Fischer ----------------
# The same independent ran for the other seat in 2024. Heideman puts Osborn's
# votes in dem_votes for that race (statewide Fischer +6.7, matching the result).
osb <- sen |>
  filter(state == "NE", base_sen_year == 2024) |>
  transmute(fips, m_osb = m_sen, tot_osb = tot_sen, rs_osb = rs_sen)
p <- left_join(p, osb, by = "fips")

# --- Baseline 2: 2024 president ----------------------------------------------
pres <- read_csv("data/national/pmheideman_v1.0.0/president_county_summary_1992_2024.csv",
                 col_types = cols(county_fips = "c", state_fips = "c", .default = "?")) |>
  filter(year == 2024) |>
  transmute(fips = county_fips, m_pres24 = margin(dem_votes, rep_votes, total_votes),
            tot_pres24 = total_votes, rs_pres24 = rshare(rep_votes, total_votes))
ak_pres <- read_csv("data-raw/crosswalks/ak_pres24_by_hd.csv", show_col_types = FALSE) |>
  transmute(fips = sprintf("AK-HD%02d", district), m_pres24 = margin(dem, rep, total),
            tot_pres24 = total, rs_pres24 = rshare(rep, total))
p <- left_join(p, bind_rows(pres, ak_pres), by = "fips")

# --- Shifts and turnout ------------------------------------------------------
p <- p |>
  mutate(shift_sen = ifelse(sen_one_party %in% TRUE, NA_real_, m26 - m_sen),  # AR 2020 had no Democrat
         shift_pres = m26 - m_pres24,
         turnout_sen = 100 * (tot26 / tot_sen - 1),
         turnout_pres = 100 * (tot26 / tot_pres24 - 1),
         shift_osb = m26 - m_osb, turnout_osb = 100 * (tot26 / tot_osb - 1),
         rs26 = rshare(r26, tot26))

# --- Demographics (optional) -------------------------------------------------
demo_cols <- c("hisp_cvap", "black_cvap", "white_cvap", "college", "income", "rural")
if (file.exists("data-raw/demographics.csv")) {
  demo <- read_csv("data-raw/demographics.csv", col_types = cols(fips = "c", .default = "d"))
  p <- left_join(p, demo, by = "fips")
} else {
  message("data-raw/demographics.csv not found: demographic columns left empty")
}
for (v in demo_cols) if (!v %in% names(p)) p[[v]] <- NA_real_

# --- Urban-rural class (optional, from 06_rucc.R) ----------------------------
if (file.exists("data-raw/rucc.csv")) {
  rucc <- read_csv("data-raw/rucc.csv", col_types = cols(fips = "c", rucc = "i"))
  # Oglala Lakota, SD is 46102 in the 2023 codes but 46113 in the election files
  rucc <- bind_rows(rucc, transmute(filter(rucc, fips == "46102"), fips = "46113", rucc))
  p <- left_join(p, rucc, by = "fips")
} else {
  message("data-raw/rucc.csv not found: urban-rural class left empty")
  p$rucc <- NA_integer_
}
p <- p |>
  mutate(homog_group = case_when(hisp_cvap >= 85 ~ "Hispanic",
                                 black_cvap >= 85 ~ "Black",
                                 white_cvap >= 85 ~ "White",
                                 TRUE ~ NA_character_))

panel <- p |>
  transmute(fips, state, county, unit, contest, base_sen_year, challenger_type, seat_status, incumbent_party,
            d26, r26, oth26, tot26, m26,
            m_sen, tot_sen, sen_one_party = sen_one_party %in% TRUE, m_pres24, tot_pres24,
            shift_sen, shift_pres, turnout_sen, turnout_pres,
            rs26, rs_sen, rs_pres24, m_osb, tot_osb, rs_osb, shift_osb, turnout_osb,
            across(all_of(demo_cols)), rucc, homog_group,
            source, source_type, tier) |>
  arrange(state, county)

# --- Checks: fail loudly rather than ship a bad join ------------------------
stopifnot(!any(duplicated(panel$fips)))
stopifnot(all(seats$state %in% panel$state))
no_base <- panel |> filter(state != "AK", is.na(m_sen))  # AR keeps m_sen; only its shift is blanked
if (nrow(no_base)) { print(no_base[, c("state", "county", "fips")]); stop("rows without a Senate baseline") }
no_pres <- panel |> filter(is.na(m_pres24))
if (nrow(no_pres)) { print(no_pres[, c("state", "county", "fips")]); stop("rows without a 2024 baseline") }
raw_tot <- raw |> filter(!is.na(county_fips) | state == "MA" | (state == "AK" & county != "House District 99")) |>
  group_by(state) |> summarise(raw = sum(total_votes))
chk <- panel |> group_by(state) |> summarise(built = sum(tot26)) |> left_join(raw_tot, by = "state")
stopifnot(isTRUE(all.equal(chk$built, chk$raw)))

dir.create("app/data", showWarnings = FALSE, recursive = TRUE)
saveRDS(panel, "app/data/panel.rds")

# --- Build info shown in the About panel -------------------------------------
expected <- c(IL = 102L)
info <- panel |>
  group_by(state) |>
  summarise(units = n(), votes = sum(tot26),
            tier = names(sort(table(tier), decreasing = TRUE))[1],
            source = names(sort(table(source), decreasing = TRUE))[1],
            .groups = "drop") |>
  mutate(expected_units = coalesce(unname(expected[state]), units),
         built = format(Sys.Date()))
write_csv(info, "app/data/build_info.csv")
cat(sprintf("panel.rds: %d rows, %d states\n", nrow(panel), n_distinct(panel$state)))
