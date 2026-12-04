# Counties with a local fight over a data center project, 2024 through Election Day 2026.
# Input: data-raw/dc_fights_raw.csv, compiled from Data Center Watch's report (Mar 2025),
# GridSight's list of 2026 data center ballot votes, Data Catalyst, the "Wins against
# data centers" list, and dcmap.us's policy tracker. Places named only as cities or
# townships were assigned to their county by hand (see notes).
# Kept: denials, withdrawals, moratoriums, bans, lawsuits, referendums, and approvals
# over organized opposition. Dropped: pure regulation (zoning standards with no project
# fight), the one pro-development vote, and anything after Nov 3 2026.
# Writes app/data/dc_fights.csv (fips, place, what, year).
library(sf)
raw <- read.csv("data-raw/dc_fights_raw.csv", stringsAsFactors = FALSE)
raw <- raw[nzchar(raw$county), ]
raw <- raw[!grepl("Regulation|Policy action|toward development|After the election", raw$notes), ]
raw <- raw[substr(raw$date_or_year, 1, 10) <= "2026-11-03", ]
co <- st_drop_geometry(readRDS("app/data/counties.rds"))
norm <- function(x) tolower(gsub("[^A-Za-z]", "", sub(" (County|Parish|city)$", "", x)))
key <- paste(co$state, norm(co$name))
raw$fips <- co$fips[match(paste(raw$state, norm(raw$county)), key)]
if (any(is.na(raw$fips))) warning("No county match: ", paste(raw$state, raw$county)[is.na(raw$fips)])
what <- c(rezoning_denied = "rezoning denied", moratorium = "moratorium", lawsuit = "lawsuit",
          referendum = "ballot vote", opposition_active = "organized opposition", withdrawn = "project withdrawn",
          approved_despite_opposition = "approved over opposition", other = "local ban or reversal")
out <- data.frame(fips = raw$fips, state = raw$state, place = raw$place, what = unname(what[raw$kind]),
                  year = substr(raw$date_or_year, 1, 4), outcome = raw$outcome)
out <- out[!is.na(out$fips), ]
write.csv(out, "app/data/dc_fights.csv", row.names = FALSE)
cat(nrow(out), "fights in", length(unique(out$fips)), "counties\n")
