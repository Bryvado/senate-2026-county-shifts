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
  AK = "Alaska reports by state house district, not borough, so it is in the scatter plots and table but not on the map. Its districts were redrawn in 2022, so the only like-for-like baseline is the 2024 president.",
  AR = "The 2020 race for this seat had no Democrat, so there is no Senate shift. Compare with the 2024 president instead.",
  FL = "A special election for the Rubio seat. The baseline is the 2022 race for that seat.",
  OH = "A special election for the Vance seat. The baseline is the 2022 race for that seat. Results are an unofficial snapshot from election week.",
  TX = "Results are an unofficial snapshot from election week.",
  IL = "Illinois has results for 24 of 102 counties, about 84% of the statewide vote. The rest draw grey.",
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
  if (b == "pres") {
    d$m_base <- d$m_pres24; d$tot_base <- d$tot_pres24
    d$shift <- d$shift_pres; d$turnout <- d$turnout_pres
    d$base_label <- "2024 president"
  } else {
    d$m_base <- d$m_sen; d$tot_base <- d$tot_sen
    d$shift <- d$shift_sen; d$turnout <- d$turnout_sen
    d$base_label <- ifelse(is.na(d$base_sen_year), "no Senate baseline",
                           paste(d$base_sen_year, "Senate"))
  }
  d
}

baseline_label <- function(b, d) {
  if (b == "pres") return("2024 president")
  yrs <- unique(stats::na.omit(d$base_sen_year))
  if (length(yrs) == 1) paste(yrs, "Senate") else "the last Senate race"
}

# Margin label with the challenger's letter (I for the independents)
lab_margin <- function(x, ind = FALSE, digits = 1) {
  out <- rwb_lab(x, digits)
  ifelse(ind & !is.na(x) & round(x, digits) > 0, sub("^D", "I", out), out)
}
lab_shift <- function(x, digits = 1) rwb_lab(x, digits)

# --- Text -------------------------------------------------------------------------
measure_title <- function(measure, state) {
  what <- switch(measure, shift = "Margin shift", turnout = "Turnout change", m26 = "2026 margin")
  if (state == "ALL") paste(what, "by county") else paste(STATE_NAMES[[state]], tolower(what))
}
measure_subtitle <- function(measure, b, d) {
  base <- baseline_label(b, d)
  switch(measure,
         shift = if (b == "pres") "Margin change 2024 president to 2026"
                 else if (base == "the last Senate race") "Margin change last race to 2026"
                 else paste("Margin change", sub(" Senate", "", base), "to 2026"),
         turnout = paste("Votes cast against", base),
         m26 = "Senate margin in points")
}
legend_title <- function(measure) switch(measure, shift = "Shift", turnout = "Turnout", m26 = "Margin")

plot_head <- function(title, subtitle, legend) {
  div(class = "plot-head",
      h3(class = "plot-title", title),
      if (!is.null(subtitle)) div(class = "plot-sub", subtitle),
      legend)
}

map_caption <- function(state, b) SOURCE_LINE

# --- Headline card ----------------------------------------------------------------
stat_tile <- function(value, label) div(class = "stat", div(class = "stat-value", value), div(class = "stat-label", label))

headline_card <- function(d, state, b, min_votes, firm_only) {
  scope <- if (state == "ALL") "All states" else STATE_NAMES[[state]]
  note <- if (state == "ALL") {
    "The overall swing leaves out Alaska and the four states with an independent challenger (ID MT NE SD). Pick a state to see its notes."
  } else STATE_NOTES[[state]]
  if (min_votes > 0 || firm_only)
    note <- paste(c(note, "Filters are on, so these numbers cover only the counties shown."), collapse = " ")

  h <- d[is.finite(d$shift), ]
  if (state == "ALL") h <- h[!h$state %in% c("AK", IND_STATES), ]

  if (nrow(h) == 0) {
    title <- if (state == "AR" && b == "sen") "Arkansas had no 2020 Democrat"
             else if (state == "AK" && b == "sen") "Alaska has no county baseline"
             else "No counties match"
    return(card(class = "headline", card_body(
      h2(class = "headline-title", title),
      p(class = "headline-note",
        if (state %in% c("AR", "AK")) note else "Lower the minimum size or turn off the source filter."))))
  }

  base_m <- sum(h$m_base * h$tot_base) / sum(h$tot_base)
  m26 <- 100 * (sum(h$d26) - sum(h$r26)) / sum(h$tot26)
  swing <- m26 - base_m
  turnout <- 100 * (sum(h$tot26) / sum(h$tot_base) - 1)
  n_d <- sum(h$shift > 0); n <- nrow(h)
  who <- if (state %in% IND_STATES) "the challenger" else "Democrats"

  title <- paste(if (state == "ALL") "Counties swung" else paste(STATE_NAMES[[state]], "swung"), lab_shift(swing))
  card(class = "headline", card_body(
    div(class = "headline-row",
        div(class = "headline-main",
            div(class = "headline-kicker", paste(scope, "against", baseline_label(b, d))),
            h2(class = "headline-title", title),
            if (!is.null(note)) p(class = "headline-note", note)),
        div(class = "stats",
            stat_tile(lab_shift(median(h$shift)), if (state == "AK") "Median district shift" else "Median county shift"),
            stat_tile(sprintf("%s of %s", format(n_d, big.mark = ","), format(n, big.mark = ",")),
                      paste(if (state == "AK") "Districts" else "Counties", "moved toward", who)),
            stat_tile(pct_lab(turnout), "Votes cast against baseline"),
            stat_tile(paste0(round(100 * mean(h$tier != "backup")), "%"), "From official sources")))
  ))
}

# --- Map styling --------------------------------------------------------------------
# One message restyles every county polygon: fill, opacity and tooltip.
map_style <- function(counties, panel, d, v, sc, state, b, measure) {
  ids <- counties$fips
  i <- match(ids, d$fips)
  in_scope <- if (state == "ALL") rep(TRUE, length(ids)) else counties$state == state
  fill <- rep(RWB$nodata, length(ids)); op <- ifelse(in_scope, 0.8, 0.12)
  has <- !is.na(i)
  fill[has] <- sc$col(v[i[has]])

  nm <- paste0("<b>", htmltools::htmlEscape(counties$name), ", ", counties$state, "</b>")
  why <- ifelse(counties$state == "AK", "Alaska reports by house district. See the table.",
         ifelse(!counties$fips %in% panel$fips, "No 2026 results yet",
                "Hidden by the size or source filter"))
  lab <- paste0(nm, "<br><span class='tt-soft'>", why, "</span>")

  if (any(has)) {
    r <- d[i[has], ]
    ind <- r$challenger_type == "IND"
    base_txt <- ifelse(is.na(r$m_base), "n/a", lab_margin(r$m_base))
    lab[has] <- paste0(
      nm[has], "<br>",
      "2026 <b>", lab_margin(r$m26, ind), "</b> &middot; ", r$base_label, " <b>", base_txt, "</b><br>",
      "Shift <b>", lab_shift(r$shift), "</b> &middot; Votes <b>", pct_lab(r$turnout), "</b><br>",
      "<span class='tt-soft'>", TIER_LABEL[r$tier], ifelse(ind, " &middot; independent challenger", ""), "</span>")
  }
  list(id = ids, fill = fill, op = op, label = lab)
}

# --- Then vs. now scatter -------------------------------------------------------------
point_size <- function(tot) 4 + 26 * sqrt(tot / max(tot, na.rm = TRUE))

axis_ticks <- function(r, fmt) {
  t <- pretty(r, 6); t <- t[t >= r[1] - 1e-9 & t <= r[2] + 1e-9]
  list(tickvals = t, ticktext = fmt(t))
}

hover_text <- function(d) {
  ind <- d$challenger_type == "IND"
  paste0("<b>", htmltools::htmlEscape(d$county), ", ", d$state, "</b><br>",
         "2026 ", lab_margin(d$m26, ind), " &middot; ", d$base_label, " ", lab_margin(d$m_base), "<br>",
         "Shift ", lab_shift(d$shift), " &middot; ", format(d$tot26, big.mark = ","), " votes")
}

then_now_plot <- function(d, sc) {
  d <- d[order(-d$tot26), ]
  r <- range(c(d$m_base, d$m26)); r <- r + c(-1, 1) * 0.04 * diff(r)
  rx <- range(d$m_base) + c(-1, 1) * 0.04 * diff(range(d$m_base))
  ry <- range(d$m26) + c(-1, 1) * 0.04 * diff(range(d$m26))
  lo <- max(rx[1], ry[1]); hi <- min(rx[2], ry[2])
  plot_ly(d, x = ~m_base, y = ~m26, type = "scatter", mode = "markers",
          text = hover_text(d), hoverinfo = "text",
          marker = list(color = sc$col(d$shift), size = point_size(d$tot26), sizemode = "diameter",
                        opacity = 0.9, line = list(color = "rgba(31,29,26,0.35)", width = 0.5))) |>
    rwb_plotly_layout(
      xaxis = c(list(range = rx), axis_ticks(rx, rwb_lab)),
      yaxis = c(list(range = ry), axis_ticks(ry, rwb_lab))) |>
    plotly::layout(
      shapes = list(
        list(type = "line", x0 = lo, y0 = lo, x1 = hi, y1 = hi, layer = "below",
             line = list(color = RWB$soft, width = 1, dash = "dot")),
        list(type = "line", x0 = 0, x1 = 0, y0 = ry[1], y1 = ry[2], layer = "below",
             line = list(color = RWB$rule, width = 1)),
        list(type = "line", y0 = 0, y1 = 0, x0 = rx[1], x1 = rx[2], layer = "below",
             line = list(color = RWB$rule, width = 1))),
      annotations = list(list(x = hi, y = hi, text = "No change", showarrow = FALSE,
                              xanchor = "right", yanchor = "bottom",
                              font = list(family = SANS, size = 11, color = RWB$soft)))) |>
    plotly::config(displaylogo = FALSE, modeBarButtonsToRemove = list("lasso2d", "select2d"))
}

# --- Demographic scatter ---------------------------------------------------------------
highlight_key <- function() {
  div(class = "rwb-legend",
      span(class = "key-dot", style = sprintf("background:%s", RWB$accent[1])), span("One group 85% or more"),
      span(class = "key-dot", style = sprintf("background:%s", RWB$nodata)), span("Other counties"))
}

demo_plot <- function(d, var, label, homog) {
  d <- d[order(-d$tot26), ]
  x <- d[[var]]
  fmt_x <- if (var == "income") function(t) paste0("$", trimws(format(t / 1000, big.mark = ",")), "k")
           else function(t) paste0(t, "%")
  cols <- if (homog) ifelse(is.na(d$homog_group), RWB$nodata, RWB$accent[1])
          else make_scale(d$shift, "shift")$col(d$shift)
  fit <- stats::lm(shift ~ x, data = data.frame(shift = d$shift, x = x), weights = d$tot26)
  xs <- seq(min(x), max(x), length.out = 50)
  ys <- stats::predict(fit, data.frame(x = xs))
  ry <- range(d$shift) + c(-1, 1) * 0.04 * diff(range(d$shift))
  rx <- range(x) + c(-1, 1) * 0.03 * diff(range(x))
  txt <- paste0(hover_text(d), "<br>", label, ": ", fmt_x(round(x, 1)),
                ifelse(is.na(d$homog_group), "", paste0("<br>", d$homog_group, " 85%+")))
  plot_ly() |>
    add_trace(x = x, y = d$shift, type = "scatter", mode = "markers", text = txt, hoverinfo = "text",
              marker = list(color = cols, size = point_size(d$tot26), sizemode = "diameter", opacity = 0.9,
                            line = list(color = "rgba(31,29,26,0.35)", width = 0.5))) |>
    add_trace(x = xs, y = ys, type = "scatter", mode = "lines", hoverinfo = "skip",
              line = list(color = RWB$ink, width = 2)) |>
    rwb_plotly_layout(xaxis = c(list(range = rx), axis_ticks(rx, fmt_x)),
                      yaxis = c(list(range = ry), axis_ticks(ry, rwb_lab))) |>
    plotly::layout(
      shapes = list(list(type = "line", y0 = 0, y1 = 0, x0 = rx[1], x1 = rx[2], layer = "below",
                         line = list(color = RWB$soft, width = 1, dash = "dot"))),
      annotations = list(list(x = xs[50], y = ys[50], text = "Vote-weighted trend", showarrow = FALSE,
                              xanchor = "right", yanchor = "bottom",
                              font = list(family = SANS, size = 11, color = RWB$ink)))) |>
    plotly::config(displaylogo = FALSE, modeBarButtonsToRemove = list("lasso2d", "select2d"))
}

# --- Tables ----------------------------------------------------------------------------
js_margin <- DT::JS(
  "function(data, type) {",
  "  if (type !== 'display') return data;",
  "  if (data === null || data === '' || isNaN(data)) return 'n/a';",
  "  var r = Math.abs(data).toFixed(1);",
  "  return r === '0.0' ? '0' : (data > 0 ? 'D+' : 'R+') + r; }")
js_pct <- DT::JS(
  "function(data, type) {",
  "  if (type !== 'display') return data;",
  "  if (data === null || data === '' || isNaN(data)) return 'n/a';",
  "  return (data > 0 ? '+' : '') + Number(data).toFixed(0) + '%'; }")

movers_table <- function(d) {
  d <- d[order(-abs(d$shift), na.last = TRUE), ]
  sc <- make_scale(d$shift, "shift")
  t <- data.frame(
    County = d$county, State = d$state, Baseline = d$base_label,
    `Then` = round(d$m_base, 2), `2026` = round(d$m26, 2), Shift = round(d$shift, 2),
    `Votes cast` = d$tot26, Turnout = round(d$turnout, 1),
    Source = unname(TIER_LABEL[d$tier]), fill = sc$col(d$shift),
    check.names = FALSE)
  DT::datatable(
    t, rownames = FALSE, escape = TRUE, class = "rwb-table compact",
    options = list(
      pageLength = 15, lengthChange = FALSE, order = list(),
      dom = "ftip",
      columnDefs = list(
        list(targets = c(3, 4, 5), render = js_margin, className = "dt-right num"),
        list(targets = 7, render = js_pct, className = "dt-right num"),
        list(targets = 6, className = "dt-right num"),
        list(targets = 9, visible = FALSE)),
      rowCallback = DT::JS("function(row, data) { $('td:eq(5)', row).css('background-color', data[9]); }")
    )) |>
    DT::formatRound("Votes cast", digits = 0, mark = ",")
}

sources_table <- function(info, panel) {
  t <- data.frame(
    State = STATE_NAMES[info$state],
    Units = ifelse(info$units < info$expected_units,
                   sprintf("%d of %d", info$units, info$expected_units), as.character(info$units)),
    `Votes counted` = info$votes,
    Status = unname(TIER_LABEL[info$tier]),
    Source = info$source,
    Notes = vapply(info$state, function(s) if (is.null(STATE_NOTES[[s]])) "" else STATE_NOTES[[s]], ""),
    check.names = FALSE)
  DT::datatable(t, rownames = FALSE, class = "rwb-table compact",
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
