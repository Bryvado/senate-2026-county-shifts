# Data centers through power bills: does a county's residential power price change,
# 2024 to 2025 (data-raw/08_power_bills.py, EIA-861), go with Shift vs. state?
# Shift vs. state compares each county with its own state's race, and the link is
# reported with and without urban-rural class held fixed.

load_dc <- function(panel, dir = "data") {
  f <- file.path(dir, "power_bills.csv")
  if (!file.exists(f)) return(panel)
  b <- read.csv(f, colClasses = c(fips = "character"))
  i <- match(panel$fips, b$fips)
  panel$rate_change <- b$rate_change[i]; panel$rate24 <- b$rate24[i]; panel$rate25 <- b$rate25[i]
  panel$pjm_share <- b$pjm_share[i]; panel$main_utility <- b$main_utility[i]
  panel
}

dc_fit <- function(d) {
  d <- d[is.finite(d$rate_change) & is.finite(d$relshift), ]
  if (nrow(d) < 10) return(NULL)
  df <- data.frame(y = d$relshift, x = d$rate_change / 10, rucc = factor(d$rucc), w = d$tot26)
  raw <- summary(stats::lm(y ~ x, df, weights = w))$coefficients["x", ]
  ctl <- if (sum(!is.na(df$rucc)) > 10 && length(unique(stats::na.omit(df$rucc))) > 1)
    summary(stats::lm(y ~ x + rucc, df, weights = w))$coefficients["x", ] else NULL
  list(b = raw[[1]], p = raw[[4]], b_ctl = if (!is.null(ctl)) ctl[[1]], p_ctl = if (!is.null(ctl)) ctl[[4]])
}

dc_title <- function(d) {
  f <- dc_fit(d)
  if (is.null(f)) return("Too few counties in view")
  p <- if (!is.null(f$p_ctl)) f$p_ctl else f$p; b <- if (!is.null(f$b_ctl)) f$b_ctl else f$b
  if (p >= 0.05) return("No clear link between bigger power bill increases and beating the state")
  paste("Counties with bigger power bill increases moved",
        if (b > 0) "more toward the challenger" else "more toward Republicans", "than their state")
}

dc_fit_text <- function(d) {
  f <- dc_fit(d); if (is.null(f)) return(NULL)
  one <- function(b, p) sprintf("%s pts %s (p %s)", formatC(abs(b), format = "f", digits = 1),
                                if (b >= 0) "toward the challenger" else "toward Republicans",
                                if (p < 0.001) "< 0.001" else paste("=", formatC(p, format = "f", digits = 3)))
  paste0("Each 10% rise in bills goes with ", one(f$b, f$p),
         if (!is.null(f$b_ctl)) paste0("; ", one(f$b_ctl, f$p_ctl), " with urban-rural class held fixed"),
         ". Vote-weighted.")
}

dc_plot <- function(d) {
  d <- d[is.finite(d$rate_change) & is.finite(d$relshift), ]
  d <- d[order(-d$tot26), ]
  sc <- make_scale(d$relshift, "relative")
  ind <- d$challenger_type == "IND"
  x <- d$rate_change
  txt <- paste0("<b>", htmltools::htmlEscape(d$county), ", ", d$state, "</b><br>vs. state <b>",
                rel_dir(d$relshift, ind), "</b><br>", htmltools::htmlEscape(d$main_utility), ": ",
                sprintf("%.1f", d$rate24), "&cent; to ", sprintf("%.1f", d$rate25), "&cent; per kWh (",
                sprintf("%+.1f%%", d$rate_change), ")")
  ry <- range(d$relshift) + c(-1, 1) * 0.04 * diff(range(d$relshift))
  rx <- range(x) + c(-1, 1) * 0.03 * diff(range(x))
  fit <- stats::lm(relshift ~ rate_change, d, weights = d$tot26)
  xs <- seq(min(x), max(x), length.out = 50)
  plot_ly() |>
    add_trace(x = x, y = d$relshift, type = "scatter", mode = "markers", text = txt, hoverinfo = "text",
              marker = list(color = sc$col(d$relshift), size = point_size(d$tot26), sizemode = "diameter",
                            opacity = 0.9, line = list(color = "rgba(31,29,26,0.35)", width = 0.5))) |>
    add_trace(x = xs, y = stats::predict(fit, data.frame(rate_change = xs)), type = "scatter",
              mode = "lines", hoverinfo = "skip", line = list(color = RWB$ink, width = 2)) |>
    rwb_plotly_layout(xaxis = c(list(range = rx), axis_ticks(rx, function(t) sprintf("%+.0f%%", t))),
                      yaxis = c(list(range = ry), axis_ticks(ry, function(t) rel_lab(t)))) |>
    plotly::layout(showlegend = FALSE, shapes = list(list(type = "line", y0 = 0, y1 = 0, x0 = 0, x1 = 1, xref = "paper",
      layer = "below", line = list(color = RWB$soft, width = 1, dash = "dot")))) |>
    plotly::config(displaylogo = FALSE, modeBarButtonsToRemove = list("lasso2d", "select2d"))
}
