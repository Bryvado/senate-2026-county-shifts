# Helpers for app.R: baselines, text, the headline card, map styling, plots and
# tables. Text follows the Election Plot Theme rules: titles of six words or
# fewer with no commas, subtitles name the measure only, legend titles of three
# words or fewer, captions hold the source line only.

STATE_NAMES <- c(
  AL = "Alabama", AK = "Alaska", AR = "Arkansas", CO = "Colorado", DE = "Delaware",
  FL = "Florida", GA = "Georgia", ID = "Idaho", IL = "Illinois", IA = "Iowa",
  KS = "Kansas", KY = "Kentucky", LA = "Louisiana", ME = "Maine", MA = "Massachusetts",
  MI = "Michigan", MN = "Minnesota", MS = "Mississippi", MT = "Montana", NE = "Nebraska",
  NH = "New Hampshire", NJ = "New Jersey", NM = "New Mexico", NC = "North Carolina",
  OH = "Ohio", OK = "Oklahoma", OR = "Oregon", RI = "Rhode Island", SC = "South Carolina",
  SD = "South Dakota", TN = "Tennessee", TX = "Texas", VA = "Virginia", WV = "West Virginia",
  WY = "Wyoming")

IND_STATES <- c("ID", "MT", "NE", "SD")

STATE_NOTES <- list(
  AK = "Alaska reports by state house district, not borough. Its districts were redrawn in 2022, so the only like-for-like baseline is the 2024 president, by district.",
  AR = "The 2020 race for this seat had no Democrat (Cotton faced only a Libertarian), so it compares with the 2024 president.",
  FL = "A special election for the Rubio seat. The baseline is the 2022 race for that seat.",
  OH = "A special election for the Vance seat. The baseline is the 2022 race for that seat. Results are an unofficial snapshot from election week.",
  TX = "Results are an unofficial snapshot from election week.",
  IL = "Illinois has results for 24 of 102 counties, about 84% of the statewide vote. The rest are hatched on the map.",
  ID = "The main challenger was an independent. The 2020 baseline was a Democrat, so part of the shift is a change of candidate.",
  MT = "The main challenger was an independent. The 2020 baseline was a Democrat, so part of the shift is a change of candidate.",
  NE = "The main challenger was an independent. The 2020 baseline was a Democrat, so part of the shift is a change of candidate.",
  SD = "The main challenger was an independent. The 2020 baseline was a Democrat, so part of the shift is a change of candidate.",
  MS = "Built from scanned county reports by OpenElections.",
  GA = "Results come from an unofficial copy of the state feed.",
  KS = "Results come from an unofficial copy of the state feed.",
  NM = "Results come from an unofficial copy of the state feed.",
  VA = "Results come from an unofficial copy of the state feed.",
  MA = "Town results are added up to counties.")

TIER_LABEL <- c(certified = "Certified", official = "Official, not yet certified", backup = "Backup source")

SOURCE_LINE <- "Source: state election offices, MIT Election Lab, OpenElections, Heideman county results 1990-2024"

# --- Baselines ---------------------------------------------------------------------
with_baseline <- function(d, b) {
  if (b == "osborn") {
    # Nebraska only: the same independent's 2024 race (Osborn vs Fischer)
    d <- d[d$state == "NE", ]
    d$m_base <- d$m_osb; d$tot_base <- d$tot_osb; d$rs_base <- d$rs_osb
    d$shift <- d$shift_osb; d$turnout <- d$turnout_osb
    d$base_label <- "2024 Senate (Osborn)"
  } else if (b == "pres") {
    d$m_base <- d$m_pres24; d$tot_base <- d$tot_pres24; d$rs_base <- d$rs_pres24
    d$shift <- d$shift_pres; d$turnout <- d$turnout_pres
    d$base_label <- "2024 president"
  } else {
    d$m_base <- d$m_sen; d$tot_base <- d$tot_sen; d$rs_base <- d$rs_sen
    d$shift <- d$shift_sen; d$turnout <- d$turnout_sen
    d$base_label <- ifelse(is.na(d$base_sen_year), "no Senate baseline",
                           paste(d$base_sen_year, "Senate"))
  }
  # Republican share change: works whoever the challenger was
  d$rshare <- d$rs26 - d$rs_base
  # Shift against the county's own state swing (vote-weighted, all counties)
  ok <- is.finite(d$shift)
  sw <- tapply(seq_len(nrow(d))[ok], d$state[ok], function(i)
    100 * (sum(d$d26[i]) - sum(d$r26[i])) / sum(d$tot26[i]) - sum(d$m_base[i] * d$tot_base[i]) / sum(d$tot_base[i]))
  d$state_swing <- as.numeric(sw[d$state])
  d$relshift <- d$shift - d$state_swing
  d
}

baseline_label <- function(b, d) {
  if (b == "pres") return("2024 president")
  if (b == "osborn") return("Osborn's 2024 race")
  yrs <- unique(stats::na.omit(d$base_sen_year))
  if (length(yrs) == 1) paste(yrs, "Senate") else "the last Senate race"
}

# Margin label with the challenger's letter (I for the independents)
lab_margin <- function(x, ind = FALSE, digits = 1) {
  out <- rwb_lab(x, digits)
  ifelse(ind & !is.na(x) & round(x, digits) > 0, sub("^D", "I", out), out)
}
lab_shift <- function(x, digits = 1, ind = FALSE) lab_margin(x, ind, digits)

# The challenger's letter for a state: I for the independent races
is_ind <- function(state) state %in% IND_STATES
# Shift vs. state in words, naming the right challenger: "4.2 pts more I"
rel_dir <- function(b, ind = FALSE, digits = 1) {
  ifelse(is.na(b), "n/a", ifelse(round(b, digits) == 0, "even",
    paste(formatC(abs(b), format = "f", digits = digits), "pts more",
          ifelse(b < 0, "R", ifelse(ind, "I", "D")))))
}
# Which challenger letter a view's counties share: "D", "I" or "D or I"
chal_letter <- function(d) {
  t <- unique(d$challenger_type[is.finite(d$shift)])
  if (!length(t) || all(t != "IND")) "D" else if (all(t == "IND")) "I" else "D or I"
}
# A swing that pools independents with Democrats can't take a party letter
swing_text <- function(swing, h, state) {
  if (state == "ALL" && any(h$challenger_type == "IND"))
    sprintf("%.1f pts toward %s", abs(swing), if (swing >= 0) "the challengers" else "Republicans")
  else lab_shift(swing, ind = is_ind(state))
}
to_ind <- function(lab, ind = TRUE) if (isTRUE(ind)) sub("^D\\+", "I+", lab) else lab

# --- Text -------------------------------------------------------------------------
# Theme rule: a subtitle names the measure only, and only when the title and the
# controls on screen don't already say it.
measure_title <- function(measure, state) {
  what <- switch(measure, shift = "Margin shift", turnout = "Turnout change",
                 rshare = "Republican share change", relshift = "Shift against the state")
  if (state == "ALL") paste(what, "by county") else paste(STATE_NAMES[[state]], tolower(what))
}
measure_subtitle <- function(measure, b, d) {
  switch(measure,
         relshift = rel_subtitle(d),
         rshare = "Republican share of all votes, 2026 minus the baseline",
         turnout = "Votes cast in 2026 against the baseline",
         NULL)
}
# Say what each county is measured against: its own state's swing, with the number
rel_subtitle <- function(d) {
  sw <- unique(as.numeric(d$state_swing)); sw <- sw[is.finite(sw)]
  st <- unique(d$state)
  if (length(st) == 1 && length(sw) == 1)
    sprintf("Each county's shift minus %s's swing of %s",
            STATE_NAMES[[st]], lab_shift(sw, ind = is_ind(st)))
  else "Each county's shift minus its own state's swing"
}
legend_title <- function(measure) switch(measure, shift = "Shift", turnout = "Turnout",
                                         rshare = "R share", relshift = "Vs. state")

plot_head <- function(title, subtitle, legend) {
  div(class = "plot-head",
      h3(class = "plot-title", title),
      if (!is.null(subtitle)) div(class = "plot-sub", subtitle),
      legend)
}

map_caption <- function(state, b) SOURCE_LINE

# Arrow map title: the share of counties that moved toward the challenger
arrow_title <- function(d, state) {
  d <- d[is.finite(d$shift), ]
  where <- if (state == "ALL") "" else paste0(STATE_NAMES[[state]], " ")
  unit <- if (state == "AK") "districts" else "counties"
  if (!nrow(d)) return(paste0(where, "shift arrows"))
  n <- sum(d$shift > 0)
  if (n == nrow(d)) paste0("Every ", where, if (state == "AK") "district" else "county", " moved toward the challenger")
  else sprintf("%s of %s %s%s moved toward the challenger", format(n, big.mark = ","),
               format(nrow(d), big.mark = ","), where, unit)
}

# --- Headline card ----------------------------------------------------------------
stat_tile <- function(value, label) div(class = "stat", div(class = "stat-value", value), div(class = "stat-label", label))

headline_card <- function(d, state, b, min_votes, firm_only, include_ind = FALSE, info = NULL) {
  ind <- is_ind(state)
  note <- if (state == "ALL") {
    left_out <- c(if (b == "sen") c("AK", "AR"), if (!include_ind) "the independent races")
    if (length(left_out)) paste0("Excludes ", if (length(left_out) > 1)
      paste(paste(head(left_out, -1), collapse = ", "), "and", tail(left_out, 1)) else left_out, ".")
  } else if (b == "osborn") {
    "Compared with Dan Osborn's own 2024 race, so this is the same independent two years apart."
  } else STATE_NOTES[[state]]
  if (min_votes > 0 || firm_only) note <- paste(c(note, "Filters are on."), collapse = " ")

  # Partial states (Illinois): say how much of the state the numbers cover
  partial <- NULL
  if (state != "ALL" && !is.null(info)) {
    r <- info[info$state == state, ]
    if (nrow(r) == 1 && r$units < r$expected_units)
      partial <- sprintf("in the %d of %d counties with results", r$units, r$expected_units)
  }

  h <- d[is.finite(d$shift), ]
  if (nrow(h) == 0) {
    title <- if (state == "AR" && b == "sen") "Arkansas had no 2020 Democrat"
             else if (state == "AK" && b == "sen") "Alaska has no Senate baseline"
             else "No counties match"
    return(card(class = "headline", card_body(
      h2(class = "headline-title", title),
      p(class = "headline-note",
        if (state %in% c("AR", "AK")) "Pick \"2024 president\" under Compare with."
        else "Loosen the filters."))))
  }

  s <- headline_numbers(h)
  unit <- if (state == "AK") "Districts" else "Counties"
  who <- if (ind) "the independent" else if (state == "ALL" && include_ind) "the challenger" else "Democrats"
  title <- paste(if (state == "ALL") "Combined vote swung" else paste(STATE_NAMES[[state]], "swung"),
                 swing_text(s$swing, h, state))
  if (!is.null(partial)) title <- paste(title, partial)
  card(class = "headline", card_body(
    div(class = "headline-row",
        div(class = "headline-main",
            h2(class = "headline-title", title),
            if (!is.null(note)) p(class = "headline-note", note)),
        div(class = "stats",
            stat_tile(sprintf("%s of %s", format(s$n_d, big.mark = ","), format(s$n, big.mark = ",")),
                      paste(unit, "moved toward", who)),
            stat_tile(pct_lab(s$turnout), "Votes cast against baseline"))))
  )
}

headline_numbers <- function(h) {
  base_m <- sum(h$m_base * h$tot_base) / sum(h$tot_base)
  m26 <- 100 * (sum(h$d26) - sum(h$r26)) / sum(h$tot26)
  list(swing = m26 - base_m, turnout = 100 * (sum(h$tot26) / sum(h$tot_base) - 1),
       n_d = sum(h$shift > 0), n = nrow(h))
}

# One line for the top bar on every chapter except The swing
headline_strip <- function(d, state, include_ind = FALSE) {
  h <- d[is.finite(d$shift), ]
  if (!nrow(h)) return(span(class = "strip-text", "No counties match"))
  s <- headline_numbers(h); ind <- is_ind(state)
  span(class = "strip-text",
       tags$b(paste(if (state == "ALL") "Combined vote swung" else paste(STATE_NAMES[[state]], "swung"),
                    swing_text(s$swing, h, state))),
       HTML(" &middot; "), sprintf("%s of %s %s toward the %s", format(s$n_d, big.mark = ","),
               format(s$n, big.mark = ","), if (state == "AK") "districts" else "counties",
               if (ind) "independent" else if (state == "ALL") "challenger" else "Democrat"))
}

# Top-bar line for Shift vs. state across states, where each county has its own reference
rel_strip <- function(d) {
  h <- d[is.finite(d$relshift), ]
  if (!nrow(h)) return(span(class = "strip-text", "No counties match"))
  span(class = "strip-text", tags$b(sprintf("%s of %s counties moved more toward the challenger than their state",
                                            format(sum(h$relshift > 0), big.mark = ","), format(nrow(h), big.mark = ","))))
}

# Top-bar line for the Republican share measure, which covers every race
rshare_strip <- function(d, state) {
  h <- d[is.finite(d$rshare), ]
  if (!nrow(h)) return(span(class = "strip-text", "No counties match"))
  ch <- 100 * sum(h$r26) / sum(h$tot26) - 100 * sum(h$rs_base / 100 * h$tot_base) / sum(h$tot_base)
  span(class = "strip-text",
       tags$b(sprintf("%s Republican share %s %.1f points", if (state == "ALL") "Combined" else STATE_NAMES[[state]],
                      if (ch < 0) "fell" else "rose", abs(ch))),
       HTML(" &middot; "), sprintf("fell in %s of %s counties", format(sum(h$rshare < 0), big.mark = ","),
               format(nrow(h), big.mark = ",")))
}

# --- Map styling --------------------------------------------------------------------
# One message restyles every county polygon: fill, opacity and tooltip.
# arrows: NULL for a shaded map, or list(lat, lng) of county centroids (by fips
# order of `counties`) to draw NYT-style shift arrows: length for the size of
# the shift, leaning left and blue toward the challenger, right and red toward
# the Republican. The counties then draw in a flat tint under the arrows.
map_style <- function(counties, panel, d, v, sc, state, b, measure, arrows = NULL) {
  ids <- counties$fips
  i <- match(ids, d$fips)
  in_scope <- if (state == "ALL") rep(TRUE, length(ids)) else counties$state == state
  fill <- rep(RWB$nodata, length(ids)); op <- ifelse(in_scope, 0.8, 0.12)
  # Counties in a race state that have no 2026 results yet (Illinois) are hatched
  pending <- !counties$fips %in% panel$fips & counties$state %in% panel$state & counties$state != "AK"
  fill[pending] <- "url(#rwb-hatch)"
  has <- !is.na(i)
  fill[has] <- sc$col(v[i[has]])

  nm <- paste0("<b>", htmltools::htmlEscape(counties$name), ", ", counties$state, "</b>")
  why <- ifelse(counties$state == "AK" & !grepl("^AK-HD", counties$fips),
                "Alaska reports by house district. See the table.",
         ifelse(pending, "No 2026 results yet",
         ifelse(!counties$fips %in% panel$fips, "No Senate race in 2026",
         ifelse(counties$state %in% IND_STATES & state == "ALL" & !counties$state %in% d$state,
                "Independent race: turn it on under Filters",
                "Hidden by a filter"))))
  lab <- paste0(nm, "<br><span class='tt-soft'>", why, "</span>")

  if (any(has)) {
    r <- d[i[has], ]
    ind <- r$challenger_type == "IND"
    base_ind <- ind & b == "osborn"
    base_txt <- ifelse(is.na(r$m_base), "n/a", lab_margin(r$m_base, base_ind))
    lab[has] <- paste0(
      nm[has], "<br>",
      "2026 <b>", lab_margin(r$m26, ind), "</b> &middot; ", r$base_label, " <b>", base_txt, "</b><br>",
      "Shift <b>", lab_margin(r$shift, ind), "</b> &middot; Votes <b>", pct_lab(r$turnout), "</b><br>",
      "R share <b>", sprintf("%.0f%%", r$rs26), "</b> (", ifelse(is.finite(r$rs_base), sprintf("%.0f%%", r$rs_base), "n/a"), " before)",
      ifelse(is.finite(r$relshift), paste0(" &middot; vs. state <b>", rel_dir(r$relshift, ind), "</b>"), ""), "<br>",
      "<span class='tt-soft'>", TIER_LABEL[r$tier], ifelse(ind, " &middot; independent challenger", ""), "</span>")
  }
  out <- list(id = ids, fill = fill, op = op, label = lab, pending = any(pending & in_scope), arrows = NULL)
  if (!is.null(arrows)) {
    out$fill[has] <- RWB$mid
    out$op[has] <- ifelse(in_scope[has], 0.9, 0.12)
    sh <- rep(NA_real_, length(ids)); sh[has] <- d$shift[i[has]]
    keep <- has & in_scope & is.finite(sh)
    ind_ch <- rep(FALSE, length(ids)); ind_ch[has] <- d$challenger_type[i[has]] == "IND"
    out$arrows <- list(lat = arrows$lat[keep], lng = arrows$lng[keep], v = round(sh[keep], 2),
                       max = sc_arrow_max(sh[keep]),
                       col_pos = RWB$dem, col_neg = RWB$rep)
  }
  out
}

# Arrow length tops out at the 98th percentile of |shift|, like the color scale
sc_arrow_max <- function(v) rwb_lim(v)[2]

arrow_key <- function(max_shift, ind = FALSE) {
  arrow_svg <- function(dir, col) {
    x2 <- if (dir > 0) 4 else 30; x1 <- if (dir > 0) 30 else 4
    htmltools::HTML(sprintf(
      '<svg width="34" height="16" viewBox="0 0 34 16" aria-hidden="true"><g stroke="%s" stroke-width="1.8" fill="none" stroke-linecap="round"><line x1="%d" y1="14" x2="%d" y2="3"/><polyline points="%s"/></g></svg>',
      col, x1, x2, if (dir > 0) "4,8 4,3 9,3" else "25,3 30,3 30,8"))
  }
  htmltools::div(
    class = "rwb-legend arrow-key",
    arrow_svg(1, RWB$dem), htmltools::span(if (ind) "Toward the independent" else "Toward the challenger"),
    arrow_svg(-1, RWB$rep), htmltools::span("Toward the Republican"),
    htmltools::span(class = "tt-soft", sprintf("Longest arrow = %s points or more", round(max_shift))))
}

# --- Then vs. now scatter -------------------------------------------------------------
point_size <- function(tot) 4 + 26 * sqrt(tot / max(tot, na.rm = TRUE))

axis_ticks <- function(r, fmt) {
  t <- pretty(r, 6); t <- t[t >= r[1] - 1e-9 & t <= r[2] + 1e-9]
  list(tickvals = t, ticktext = fmt(t))
}

hover_text <- function(d) {
  ind <- d$challenger_type == "IND"
  dot <- " \u00b7 "   # plotly does not decode HTML entities such as &middot;
  paste0("<b>", htmltools::htmlEscape(d$county), ", ", d$state, "</b><br>",
         "2026 ", lab_margin(d$m26, ind), dot, d$base_label, " ",
         lab_margin(d$m_base, ind & grepl("Osborn", d$base_label)), "<br>",
         "Shift ", lab_margin(d$shift, ind), dot, format(d$tot26, big.mark = ","), " votes")
}

# --- States: one dumbbell per state -----------------------------------------------
SEAT_LABEL <- c(open = "Open seat", incumbent = "Incumbent ran", appointed = "Appointed incumbent ran")

state_summary <- function(d) {
  d <- d[is.finite(d$shift), ]
  if (!nrow(d)) return(NULL)
  out <- do.call(rbind, lapply(split(d, d$state), function(x) data.frame(
    state = x$state[1], base = sum(x$m_base * x$tot_base) / sum(x$tot_base),
    now = 100 * (sum(x$d26) - sum(x$r26)) / sum(x$tot26),
    votes = sum(x$tot26), ind = x$challenger_type[1] == "IND",
    seat = x$seat_status[1], label = x$base_label[1])))
  out$swing <- out$now - out$base
  out[order(out$swing), ]
}

states_plot <- function(s, focus = "ALL") {
  if (!focus %in% s$state) focus <- "ALL"
  s$name <- paste0(STATE_NAMES[s$state], ifelse(s$ind, " (I)", ""))
  s$name <- factor(s$name, levels = s$name)
  sc <- make_scale(s$swing, "shift")
  col <- sc$col(s$swing)
  lab <- function(x, ind) lab_margin(x, ind)
  txt <- paste0("<b>", s$name, "</b><br>", s$label, " ", lab(s$base, FALSE), " \u2192 2026 ", lab(s$now, s$ind),
                "<br>Swing ", lab(s$swing, s$ind), " \u00b7 ", SEAT_LABEL[s$seat])
  segs <- lapply(seq_len(nrow(s)), function(i) list(
    type = "line", x0 = s$base[i], x1 = s$now[i], y0 = as.character(s$name[i]), y1 = as.character(s$name[i]),
    layer = "below", line = list(color = col[i], width = 3),
    opacity = if (focus == "ALL" || s$state[i] == focus) 1 else 0.3))
  rx <- range(c(s$base, s$now)); rx <- rx + c(-0.05, 0.22) * diff(rx)
  plot_ly(s, source = "states", customdata = ~state) |>
    add_trace(x = ~base, y = ~name, type = "scatter", mode = "markers", hoverinfo = "text", text = txt,
              marker = list(color = RWB$paper, size = 8, line = list(color = RWB$soft, width = 1.5))) |>
    add_trace(x = ~now, y = ~name, type = "scatter", mode = "markers", hoverinfo = "text", text = txt,
              marker = list(color = col, size = 10,
                            opacity = if (focus == "ALL") 1 else ifelse(s$state == focus, 1, 0.3),
                            symbol = ifelse(s$seat == "open", "diamond", "circle"),
                            line = list(color = RWB$ink, width = 0.6))) |>
    add_trace(x = rx[2], y = ~name, type = "scatter", mode = "text", hoverinfo = "skip",
              text = lab(s$swing, s$ind), textposition = "middle left",
              textfont = list(family = SANS, size = 12, color = RWB$ink)) |>
    rwb_plotly_layout(xaxis = c(list(range = rx), axis_ticks(rx, rwb_lab)),
                      yaxis = list(title = list(text = ""), tickfont = list(family = SANS, size = 12, color = RWB$ink),
                                  tickmode = "array", tickvals = levels(s$name), ticktext = levels(s$name),
                                  gridcolor = RWB$mid)) |>
    plotly::layout(shapes = c(segs, list(list(type = "line", x0 = 0, x1 = 0, y0 = 0, y1 = 1, yref = "paper",
                                              layer = "below", line = list(color = RWB$rule, width = 1)))),
                   margin = list(l = 110, r = 8, t = 8, b = 36), clickmode = "event") |>
    plotly::config(displaylogo = FALSE, modeBarButtonsToRemove = list("lasso2d", "select2d"))
}

states_key <- function(base_label = "Baseline") {
  div(class = "rwb-legend",
      span(class = "key-dot", style = sprintf("background:%s;border:1.5px solid %s", RWB$paper, RWB$soft)),
      span(sub("^the l", "L", base_label)),
      span(class = "key-dot", style = sprintf("background:%s", RWB$dem)), span("2026, incumbent ran"),
      span(class = "key-dot key-diamond", style = sprintf("background:%s", RWB$dem)), span("2026, open seat"))
}

# --- Demographic scatter ---------------------------------------------------------------
highlight_key <- function() {
  div(class = "rwb-legend",
      span(class = "key-dot", style = sprintf("background:%s", RWB$accent[1])), span("One group 85% or more"),
      span(class = "key-dot", style = sprintf("background:%s", RWB$nodata)), span("Other counties"))
}

RUCC_SHORT <- c(`1` = "1 Big metro", `2` = "2", `3` = "3 Small metro", `4` = "4", `5` = "5",
                `6` = "6 Town", `7` = "7", `8` = "8", `9` = "9 Rural")
RUCC_LONG <- c(`1` = "metro, 1 million or more", `2` = "metro, 250,000 to 1 million", `3` = "metro, under 250,000",
               `4` = "nonmetro, 20,000+ urban, next to a metro", `5` = "nonmetro, 20,000+ urban, not next to a metro",
               `6` = "nonmetro, 5,000-20,000 urban, next to a metro", `7` = "nonmetro, 5,000-20,000 urban, not next to a metro",
               `8` = "nonmetro, under 5,000 urban, next to a metro", `9` = "nonmetro, under 5,000 urban, not next to a metro")

# Vote-weighted slope and R-squared, for the line under the chart title
demo_fit_text <- function(d, var) {
  d <- d[is.finite(d[[var]]) & is.finite(d$shift), ]
  if (nrow(d) < 3) return(NULL)
  fit <- stats::lm(shift ~ x, data = data.frame(shift = d$shift, x = d[[var]]), weights = d$tot26)
  b <- unname(stats::coef(fit)[2]); r2 <- summary(fit)$r.squared
  per <- if (var == "rucc") "step more rural" else if (var == "income") "$10k more"
         else if (var == "turnout") "10 points more turnout change"
         else if (var == "m_base") "10 points bluer baseline" else "10 points more"
  b <- if (var == "income") b * 10000 else if (var == "rucc") b else b * 10   # per $10k, class step, or 10 points
  sprintf("Each %s goes with a %s point %s shift (vote-weighted, R\u00b2 = %.2f).",
          per, formatC(abs(b), format = "f", digits = 1), if (b >= 0) "bluer" else "redder", r2)
}

# Chart title that states the finding, hedged by how much of the shift it explains
DEMO_SUBJECT <- c(rucc = "More rural counties", hisp_cvap = "Counties with more Hispanic voters",
                  black_cvap = "Counties with more Black voters", white_cvap = "Counties with more white voters",
                  college = "More college-educated counties", income = "Higher-income counties",
                  turnout = "Counties where turnout held up", m_base = "Counties that were bluer before")
demo_title <- function(d, var) {
  d <- d[is.finite(d[[var]]) & is.finite(d$shift), ]
  if (nrow(d) < 3) return("Shift by county makeup")
  fit <- stats::lm(shift ~ x, data = data.frame(shift = d$shift, x = d[[var]]), weights = d$tot26)
  b <- unname(stats::coef(fit)[2]); r2 <- summary(fit)$r.squared
  if (r2 < 0.02) return(paste("Little link between", switch(var, rucc = "urban-rural class", income = "income",
    turnout = "turnout change", m_base = "the baseline margin", college = "college share",
    tolower(sub("^Counties with more ", "", DEMO_SUBJECT[[var]]))), "and the shift"))
  paste(DEMO_SUBJECT[[var]], "swung", if (r2 < 0.15) "a little" else "", if (b > 0) "more" else "less", "toward the challenger") |>
    gsub(pattern = "  ", replacement = " ")
}

demo_plot <- function(d, var, label, homog, ind = FALSE) {
  d <- d[order(-d$tot26), ]
  x <- d[[var]]
  if (var == "rucc") {               # whole classes 1-9: spread the dots a little
    set.seed(1); x_raw <- x; x <- x + stats::runif(length(x), -0.28, 0.28)
  }
  fmt_x <- if (var == "rucc") function(t) RUCC_SHORT[as.character(round(t))]
           else if (var == "income") function(t) paste0("$", trimws(format(t / 1000, big.mark = ",")), "k")
           else if (var == "turnout") function(t) pct_lab(t)
           else if (var == "m_base") function(t) rwb_lab(t)
           else function(t) paste0(t, "%")
  cols <- if (homog) ifelse(is.na(d$homog_group), RWB$nodata, RWB$accent[1])
          else make_scale(d$shift, "shift")$col(d$shift)
  fit <- stats::lm(shift ~ x, data = data.frame(shift = d$shift, x = x), weights = d$tot26)
  xs <- seq(min(x), max(x), length.out = 50)
  ys <- stats::predict(fit, data.frame(x = xs))
  ry <- range(d$shift) + c(-1, 1) * 0.04 * diff(range(d$shift))
  rx <- range(x) + c(-1, 1) * 0.03 * diff(range(x))
  if (var == "rucc") x_lab <- paste0(x_raw, " (", RUCC_LONG[as.character(x_raw)], ")") else x_lab <- fmt_x(round(x, 1))
  txt <- paste0(hover_text(d), "<br>", label, ": ", x_lab,
                ifelse(is.na(d$homog_group) | var == "turnout", "", paste0("<br>", d$homog_group, " 85%+")))
  plot_ly() |>
    add_trace(x = x, y = d$shift, type = "scatter", mode = "markers", text = txt, hoverinfo = "text",
              marker = list(color = cols, size = point_size(d$tot26), sizemode = "diameter", opacity = 0.9,
                            line = list(color = "rgba(31,29,26,0.35)", width = 0.5))) |>
    add_trace(x = xs, y = ys, type = "scatter", mode = "lines", hoverinfo = "skip",
              line = list(color = RWB$ink, width = 2)) |>
    add_trace(x = x[1:min(3, length(x))], y = d$shift[1:min(3, length(x))], type = "scatter", mode = "text",
              text = paste0(d$county[1:min(3, length(x))], ", ", d$state[1:min(3, length(x))]),
              textposition = "top center", hoverinfo = "skip",
              textfont = list(family = SANS, size = 11, color = RWB$ink)) |>
    rwb_plotly_layout(xaxis = c(list(range = rx), if (var == "rucc") list(tickmode = "array", tickvals = 1:9, ticktext = unname(RUCC_SHORT[as.character(1:9)])) else axis_ticks(rx, fmt_x)),
                      yaxis = c(list(range = ry), axis_ticks(ry, function(t) to_ind(rwb_lab(t), ind)))) |>
    plotly::layout(
      shapes = list(list(type = "line", y0 = 0, y1 = 0, x0 = rx[1], x1 = rx[2], layer = "below",
                         line = list(color = RWB$soft, width = 1, dash = "dot"))),
      annotations = list(list(x = xs[50], y = ys[50], text = "Vote-weighted trend", showarrow = FALSE,
                              xanchor = "right", yanchor = "bottom",
                              font = list(family = SANS, size = 11, color = RWB$ink)))) |>
    plotly::config(displaylogo = FALSE, modeBarButtonsToRemove = list("lasso2d", "select2d"))
}

# --- Tables ----------------------------------------------------------------------------
# Margin cells read D+ or I+ from the row's hidden challenger-letter column
js_margin <- function(letter_col) DT::JS(
  "function(data, type, row) {",
  "  if (type !== 'display') return data;",
  "  if (data === null || data === '' || isNaN(data)) return 'n/a';",
  "  var r = Math.abs(data).toFixed(1);",
  sprintf("  return r === '0.0' ? '0' : (data > 0 ? row[%d] + '+' : 'R+') + r; }", letter_col))
js_pct <- DT::JS(
  "function(data, type) {",
  "  if (type !== 'display') return data;",
  "  if (data === null || data === '' || isNaN(data)) return 'n/a';",
  "  return (data > 0 ? '+' : '') + Number(data).toFixed(0) + '%'; }")

# dir: "pos" lists the biggest moves toward the challenger, "neg" toward Republicans
movers_table <- function(d, dir = "pos") {
  d <- d[is.finite(d$shift), ]
  d <- d[order(if (dir == "neg") d$shift else -d$shift), ]
  sc <- make_scale(d$shift, "shift")
  ind <- d$challenger_type == "IND"
  t <- data.frame(
    County = d$county, State = d$state,
    `Then` = round(d$m_base, 2), `2026` = round(d$m26, 2), Shift = round(d$shift, 2),
    `Votes cast` = d$tot26, Turnout = round(d$turnout, 1),
    Source = unname(TIER_LABEL[d$tier]), Seat = unname(SEAT_LABEL[d$seat_status]), fill = sc$col(d$shift),
    ink = ifelse(abs(d$shift) > 0.6 * sc$lim[2], "#FFFFFF", RWB$ink),
    ch = ifelse(ind, "I", "D"), ch_then = ifelse(ind & grepl("Osborn", d$base_label), "I", "D"),
    check.names = FALSE)
  DT::datatable(
    t, rownames = FALSE, escape = TRUE, class = "rwb-table compact",
    options = list(
      pageLength = 15, lengthChange = FALSE, order = list(),
      dom = "ftip",
      columnDefs = list(
        list(targets = 2, render = js_margin(12), className = "dt-right num"),
        list(targets = c(3, 4), render = js_margin(11), className = "dt-right num"),
        list(targets = 6, render = js_pct, className = "dt-right num"),
        list(targets = 5, className = "dt-right num"),
        list(targets = 9:12, visible = FALSE)),
      rowCallback = DT::JS("function(row, data) { $('td:eq(4)', row).css({'background-color': data[9], 'color': data[10]}); }")
    )) |>
    DT::formatRound("Votes cast", digits = 0, mark = ",")
}

# Public source names and links for the Sources tab, by state
SRC <- list(
  medsl = c("MIT Election Data and Science Lab, from official state results", "https://github.com/MEDSL/2026-elections-official"),
  oe = c("OpenElections", "https://openelections.net/"),
  usavote = c("Unofficial copy of the state's results feed (usavote)", "https://github.com/Johnesco/usavote"),
  pushbuild = c("Election-week snapshot (pushbuild)", "https://github.com/pushbuild/us-2026-election-results"))
STATE_SOURCES <- list(
  AK = c("Alaska Division of Elections", "https://www.elections.alaska.gov/"),
  AL = c("Alabama Secretary of State", "https://www.sos.alabama.gov/alabama-votes"),
  AR = c("Arkansas Secretary of State", "https://www.sos.arkansas.gov/elections"),
  CO = c("Colorado Secretary of State", "https://www.sos.state.co.us/pubs/elections/"),
  DE = c("Delaware Department of Elections", "https://elections.delaware.gov/"),
  FL = c("Florida Division of Elections", "https://dos.fl.gov/elections/"),
  GA = SRC$usavote, IA = c("Iowa Secretary of State", "https://sos.iowa.gov/elections/"),
  ID = SRC$medsl, IL = c("County clerks and election authorities", "https://www.elections.il.gov/"),
  KS = SRC$usavote, KY = c("Kentucky State Board of Elections", "https://elect.ky.gov/"),
  LA = SRC$medsl, MA = c("Massachusetts Secretary of the Commonwealth", "https://electionstats.state.ma.us/"),
  ME = c("Maine Secretary of State", "https://www.maine.gov/sos/cec/elec/"),
  MI = c("Michigan Secretary of State", "https://www.michigan.gov/sos/elections"),
  MN = SRC$oe, MS = c("OpenElections, from county reports", "https://openelections.net/"),
  MT = c("Montana Secretary of State", "https://sosmt.gov/elections/"),
  NC = c("North Carolina State Board of Elections", "https://www.ncsbe.gov/results-data"),
  NE = c("Nebraska Secretary of State", "https://sos.nebraska.gov/elections"),
  NH = c("New Hampshire Secretary of State", "https://www.sos.nh.gov/elections"),
  NJ = c("New Jersey Division of Elections", "https://www.nj.gov/state/elections/"),
  NM = SRC$usavote, OH = SRC$pushbuild, OK = SRC$oe,
  OR = c("Oregon Secretary of State", "https://sos.oregon.gov/elections/"),
  RI = c("Rhode Island Board of Elections", "https://elections.ri.gov/"),
  SC = SRC$oe, SD = SRC$oe,
  TN = c("Tennessee Secretary of State", "https://sos.tn.gov/elections"),
  TX = SRC$pushbuild, VA = SRC$usavote,
  WV = c("West Virginia Secretary of State", "https://sos.wv.gov/elections/"),
  WY = c("Wyoming Secretary of State", "https://sos.wyo.gov/Elections/"))

sources_table <- function(info, panel) {
  src <- vapply(info$state, function(s) {
    x <- STATE_SOURCES[[s]]
    if (is.null(x)) "" else sprintf('<a href="%s" target="_blank" rel="noopener">%s</a>', x[2], htmltools::htmlEscape(x[1]))
  }, "")
  t <- data.frame(
    State = STATE_NAMES[info$state],
    Units = ifelse(info$units < info$expected_units,
                   sprintf("%d of %d", info$units, info$expected_units), as.character(info$units)),
    `Votes counted` = info$votes,
    Status = unname(TIER_LABEL[info$tier]),
    Source = src,
    Notes = vapply(info$state, function(s) if (is.null(STATE_NOTES[[s]])) "" else STATE_NOTES[[s]], ""),
    check.names = FALSE)
  t <- t[order(t$State), ]
  DT::datatable(t, rownames = FALSE, class = "rwb-table compact", escape = setdiff(names(t), "Source"),
                options = list(pageLength = 40, dom = "ft", ordering = TRUE)) |>
    DT::formatRound("Votes counted", digits = 0, mark = ",")
}

# --- CARTO basemaps -----------------------------------------------------------------
# CARTO raster tiles need a key (sent as ?key=) or they carry an "API key
# required" watermark. The key comes from the CARTO environment variable, set
# in Connect Cloud; it is never stored in the repo. Raster tile keys are sent
# to the browser in every tile URL, so use a key made for this app only.
CARTO_KEY <- Sys.getenv("CARTO")
CARTO_ATTRIB <- '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors, &copy; <a href="https://carto.com/attributions">CARTO</a>'

# Each style is a base layer and an optional label layer drawn above the counties
BASEMAPS <- list(
  light_nolabels = list(label = "Positron, no labels", base = "light_nolabels", labels = NULL),
  light_labels_on_top = list(label = "Positron, labels on top", base = "light_nolabels", labels = "light_only_labels"),
  voyager_nolabels = list(label = "Voyager, no labels", base = "rastertiles/voyager_nolabels", labels = NULL),
  voyager_labels_on_top = list(label = "Voyager, labels on top", base = "rastertiles/voyager_nolabels",
                               labels = "rastertiles/voyager_only_labels"),
  none = list(label = "No basemap", base = NULL, labels = NULL))
basemap_choices <- setNames(names(BASEMAPS), vapply(BASEMAPS, `[[`, "", "label"))

carto_url <- function(style, key = CARTO_KEY) {
  url <- sprintf("https://{s}.basemaps.cartocdn.com/%s/{z}/{x}/{y}{r}.png", style)
  if (nzchar(key)) paste0(url, "?key=", utils::URLencode(key, reserved = TRUE)) else url
}

set_basemap <- function(map, style_id) {
  if (is.null(style_id) || !style_id %in% names(BASEMAPS)) style_id <- "light_nolabels"
  bm <- BASEMAPS[[style_id]]
  map <- map |> leaflet::clearGroup("basemap")
  opts <- function(pane) leaflet::tileOptions(subdomains = "abcd", maxZoom = 20, pane = pane,
                                              detectRetina = FALSE)
  if (!is.null(bm$base))
    map <- map |> leaflet::addTiles(urlTemplate = carto_url(bm$base), attribution = CARTO_ATTRIB,
                                    group = "basemap", options = opts("tilePane"))
  if (!is.null(bm$labels))
    map <- map |> leaflet::addTiles(urlTemplate = carto_url(bm$labels), group = "basemap",
                                    options = opts("cartoLabels"))
  map
}

# --- About page --------------------------------------------------------------------
about_text <- function() {
  div(class = "about-text",
      h2(class = "plot-title", "About the data"),
      p("Each county's margin is the main challenger minus the Republican, in points of all votes cast.",
        "The shift is the 2026 margin minus the baseline margin: the last race for the same seat, or the 2024 presidential vote.",
        "Blue moved toward the challenger, red toward the Republican."),
      p(tags$b("Shift vs. state"), "is a county's shift minus its whole state's swing, so it shows which places beat their state.",
        tags$b("R share change"), "is the Republican's share of all votes, 2026 minus the baseline. It doesn't depend on who the challenger was,",
        "so it also covers the four independent races (Idaho, Montana, Nebraska, South Dakota) and Arkansas, where the 2020 race had no Democrat.",
        "Shift vs. state covers the independent races too, since each county is measured against its own state's race."),
      p(tags$b("Data centers"), "are tested two ways in Who moved, both against Shift vs. state so each county is compared with its own race.",
        tags$b("Power bill change"), "is the residential price change from 2024 to 2025 for the utilities that serve a county",
        "(EIA Form 861 via Catalyst Cooperative's PUDL, utilities weighted by their customers in the state).",
        tags$b("Local data center fight"), "marks counties with a rezoning fight, moratorium, lawsuit or referendum over a data center project since 2024,",
        "compiled from Data Center Watch and news coverage. Neighboring counties share a utility, so the p-values overstate certainty."),
      p("Alaska reports by state house district. Pick Alaska on The swing for its ranked-choice count, built from the state's cast vote records, one per ballot."),
      p("2026 results are a mix of certified, official uncertified and backup sources while states finish certifying.",
        "County data show how places moved, not how groups of voters moved."),
      p(class = "plot-sub", SOURCE_LINE))
}
