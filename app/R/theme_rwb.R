# Election Plot Theme for the web: the tokens and scale rules from Bryson's
# "Election Plot Theme" design system (palette, ramps, clipping, label format),
# carried over from its ggplot implementation (theme_rwb.R) to leaflet, plotly
# and bslib. Values are copied from the system's tokens.json; change them there
# first.

RWB <- list(
  paper = "#FBF9F4", mid = "#F4F1EA", ink = "#1F1D1A", soft = "#5E5A52",
  rule = "#DDD8CC", nodata = "#C9C5BC", hatch = "#8A857B",
  dem = "#2A609E", rep = "#A9302E", other = "#B8862B",
  margin = c("#A9302E", "#C9574A", "#E39A7E", "#F3D2BF", "#F4F1EA",
             "#CBDDEA", "#8DB5D6", "#4A88BD", "#2A609E"),
  metric = c("#DCEBE6", "#A5CFC6", "#5FA9A0", "#2A7F7A", "#0F5257"),
  accent = c("#0F5257", "#1F1D1A", "#5FA9A0"),
  serif = "Source Serif 4", sans = "IBM Plex Sans Condensed")
RWB$shift <- RWB$margin[2:8]   # stops at rep-3 / dem-3 so a shift map never passes for a results map
# Turnout change: gold for fewer votes, teal for more, paper at zero
RWB$change <- c("#8F6620", "#B8862B", "#DCC08A", "#F4F1EA", "#A5CFC6", "#5FA9A0", "#0F5257")

FONT_LINK <- "https://fonts.googleapis.com/css2?family=IBM+Plex+Sans+Condensed:wght@400;500&family=Source+Serif+4:wght@600&display=swap"
SANS <- "'IBM Plex Sans Condensed', 'Arial Narrow', sans-serif"
SERIF <- "'Source Serif 4', Georgia, serif"

# --- Scale rules ---------------------------------------------------------------
# Each plot stands alone: clip at the 98th percentile of |x|, mirror around 0.
rwb_lim <- function(x, p = 0.98) {
  m <- unname(quantile(abs(x), p, na.rm = TRUE))
  if (!is.finite(m) || m == 0) m <- 1
  c(-m, m)
}
metric_lim <- function(x) {
  l <- unname(quantile(x, c(0.02, 0.98), na.rm = TRUE))
  if (!all(is.finite(l)) || l[1] == l[2]) l <- c(min(x, 0, na.rm = TRUE), max(x, 1, na.rm = TRUE))
  l
}
squish <- function(x, lim) pmin(pmax(x, lim[1]), lim[2])

# Tick labels read R+20, 0, D+20
rwb_lab <- function(b, digits = 0) {
  r <- round(b, digits)
  ifelse(is.na(b), "n/a",
         ifelse(r == 0, "0", paste0(ifelse(b > 0, "D+", "R+"), formatC(abs(r), format = "f", digits = digits))))
}
# Points more (+) or less (-) toward the challenger than the state as a whole
rel_lab <- function(b, digits = 0)
  ifelse(is.na(b), "n/a", ifelse(round(b, digits) == 0, "0",
         paste0(ifelse(b > 0, "+", "-"), formatC(abs(b), format = "f", digits = digits))))
pct_lab <- function(b, digits = 0)
  ifelse(is.na(b), "n/a", paste0(ifelse(b > 0, "+", ""), formatC(b, format = "f", digits = digits), "%"))

# A scale object: colour function, limits, ticks and labels in one place so the
# map, legend strip, scatter and table all agree.
make_scale <- function(x, kind = c("shift", "margin", "metric", "change", "rshare", "relative")) {
  kind <- match.arg(kind)
  if (kind == "relative") {
    # Shift against the state: not a party colour, because a county can trail its
    # state's swing while still moving toward the challenger. Gold trails, teal beats.
    lim <- rwb_lim(x); cols <- RWB$change
    ticks <- c(-lim[2], 0, lim[2])
    lab <- function(b) rel_lab(b)
  } else if (kind == "rshare") {
    # Republican share change: red when the R share rose, blue when it fell
    lim <- rwb_lim(x); cols <- rev(RWB$shift)
    ticks <- c(-lim[2], 0, lim[2])
    lab <- function(b) ifelse(is.na(b), "n/a", ifelse(round(b) == 0, "0",
                              paste0(ifelse(b > 0, "+", "\u2212"), formatC(abs(b), format = "f", digits = 0), " pts")))
  } else if (kind == "change") {
    lim <- rwb_lim(x); cols <- RWB$change
    ticks <- c(-lim[2], 0, lim[2])
    lab <- function(b) pct_lab(b)
  } else if (kind == "metric") {
    lim <- metric_lim(x); cols <- RWB$metric
    ticks <- pretty(lim, 4); ticks <- ticks[ticks >= lim[1] & ticks <= lim[2]]
    lab <- function(b) pct_lab(b)
  } else {
    lim <- rwb_lim(x); cols <- if (kind == "shift") RWB$shift else RWB$margin
    m <- lim[2]; step <- pretty(c(0, m), 2)[2]
    ticks <- c(-step, 0, step); if (step > m) ticks <- c(-m, 0, m)
    ticks <- c(-m, ticks[abs(ticks) < m * 0.85], m)
    lab <- function(b) rwb_lab(b)
  }
  ramp <- grDevices::colorRamp(cols, space = "Lab")
  col <- function(v) {
    out <- rep(RWB$nodata, length(v))
    ok <- is.finite(v)
    if (any(ok)) {
      t <- (squish(v[ok], lim) - lim[1]) / diff(lim)
      out[ok] <- grDevices::rgb(ramp(t), maxColorValue = 255)
    }
    out
  }
  list(kind = kind, lim = lim, cols = cols, col = col, ticks = unique(ticks), lab = lab)
}

# The legend strip: one thin line under the subtitle, left aligned.
# ind = TRUE labels the challenger end I+ (independent races); pending = TRUE adds
# the hatched "results not in" key; has_data = FALSE draws no ramp at all.
legend_strip <- function(sc, title = NULL, width = 160, ind = FALSE, pending = FALSE, has_data = TRUE, chal = "D") {
  grad <- paste0("linear-gradient(90deg,", paste(sc$cols, collapse = ","), ")")
  ends <- sc$lab(sc$lim)
  if (ind) ends[2] <- sub("^D\\+", "I+", ends[2])
  if (sc$kind == "relative") ends <- c(sprintf("%s more R", sub("^-", "", ends[1])), sprintf("%s more %s", sub("^\\+", "", ends[2]), chal))
  if (sc$kind == "change") ends <- c(sprintf("%s fewer votes", sub("^-", "", ends[1])), paste(ends[2], "more"))
  htmltools::div(
    class = "rwb-legend",
    if (has_data) htmltools::tagList(
      if (!is.null(title)) htmltools::span(class = "rwb-legend-title", title),
      htmltools::span(ends[1]),
      htmltools::tags$i(style = sprintf("background:%s;width:%dpx", grad, width)),
      htmltools::span(ends[2])),
    htmltools::span(class = "rwb-legend-nd", htmltools::tags$b(), "No data"),
    if (pending) htmltools::span(class = "rwb-legend-nd", htmltools::tags$b(class = "hatch"), "Results not in yet"))
}

# --- plotly layout in the theme -------------------------------------------------
rwb_plotly_layout <- function(p, xaxis = list(), yaxis = list()) {
  ax <- list(title = list(text = ""), gridcolor = RWB$rule, gridwidth = 0.5, zeroline = FALSE,
             tickfont = list(family = SANS, size = 12, color = RWB$soft), linecolor = RWB$rule,
             showline = FALSE)
  plotly::layout(
    p,
    paper_bgcolor = RWB$paper, plot_bgcolor = RWB$paper,
    font = list(family = SANS, color = RWB$ink, size = 12),
    margin = list(l = 44, r = 8, t = 8, b = 36),
    xaxis = modifyList(ax, xaxis), yaxis = modifyList(ax, yaxis),
    showlegend = FALSE,
    hoverlabel = list(bgcolor = "#FFFFFF", bordercolor = RWB$rule,
                      font = list(family = SANS, color = RWB$ink, size = 12)))
}
