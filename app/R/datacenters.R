# Data centers: two county-level tests against Shift vs. state
#   bills: residential power price change 2024-25 (data-raw/08_power_bills.py, EIA-861)
#   fight: a local fight over a data center project (data-raw/dc_fights.csv, news and trackers)
# Both use Shift vs. state, so each county is compared with its own state's race,
# and both report the link with and without urban-rural class held fixed.

dc_col <- function(var) if (var == "bills") "rate_change" else "fight"

load_dc <- function(panel, dir = "data") {
  f <- file.path(dir, "power_bills.csv")
  if (file.exists(f)) {
    b <- read.csv(f, colClasses = c(fips = "character"))
    i <- match(panel$fips, b$fips)
    panel$rate_change <- b$rate_change[i]; panel$rate24 <- b$rate24[i]; panel$rate25 <- b$rate25[i]
    panel$pjm_share <- b$pjm_share[i]; panel$main_utility <- b$main_utility[i]
  }
  f <- file.path(dir, "dc_fights.csv")
  if (file.exists(f)) {
    x <- read.csv(f, colClasses = c(fips = "character"))
    x <- x[nzchar(x$fips), ]
    lab <- tapply(paste0(x$place, ": ", x$what, " (", x$year, ")"), x$fips, paste, collapse = "<br>")
    panel$fight <- as.integer(panel$fips %in% x$fips)
    panel$fight_text <- unname(lab[panel$fips])
  }
  panel
}

dc_fit <- function(d, var) {
  d <- d[is.finite(d[[dc_col(var)]]) & is.finite(d$relshift), ]
  if (nrow(d) < 10 || length(unique(d[[dc_col(var)]])) < 2) return(NULL)
  scale_x <- if (var == "bills") 10 else 1
  df <- data.frame(y = d$relshift, x = d[[dc_col(var)]] / scale_x, rucc = factor(d$rucc), w = d$tot26)
  raw <- summary(stats::lm(y ~ x, df, weights = w))$coefficients["x", ]
  ctl <- if (sum(!is.na(df$rucc)) > 10 && length(unique(stats::na.omit(df$rucc))) > 1)
    summary(stats::lm(y ~ x + rucc, df, weights = w))$coefficients["x", ] else NULL
  list(b = raw[[1]], p = raw[[4]], b_ctl = if (!is.null(ctl)) ctl[[1]], p_ctl = if (!is.null(ctl)) ctl[[4]],
       n = nrow(d), n_fight = if (var == "fight") sum(d$fight == 1) else NA)
}

dc_title <- function(d, var) {
  f <- dc_fit(d, var)
  if (is.null(f)) return(if (var == "fight") "Too few counties with a fight in view" else "Too few counties in view")
  p <- if (!is.null(f$p_ctl)) f$p_ctl else f$p; b <- if (!is.null(f$b_ctl)) f$b_ctl else f$b
  subject <- if (var == "bills") "bigger power bill increases" else "a data center fight"
  if (p >= 0.05) return(paste("No clear link between", subject, "and beating the state"))
  paste("Counties with", subject, "moved", if (b > 0) "more toward the challenger" else "more toward Republicans",
        "than their state")
}

dc_fit_text <- function(d, var) {
  f <- dc_fit(d, var); if (is.null(f)) return(NULL)
  per <- if (var == "bills") "Each 10% rise in bills goes with" else
    sprintf("The %d fight counties ran", f$n_fight)
  one <- function(b, p) sprintf("%s pts %s (p %s)", formatC(abs(b), format = "f", digits = 1),
                                if (b >= 0) "toward the challenger" else "toward Republicans",
                                if (p < 0.001) "< 0.001" else paste("=", formatC(p, format = "f", digits = 3)))
  paste0(per, " ", one(f$b, f$p), if (var == "fight") " vs. other counties" else "",
         if (!is.null(f$b_ctl)) paste0("; ", one(f$b_ctl, f$p_ctl), " with urban-rural class held fixed"),
         ". Vote-weighted.")
}

dc_plot <- function(d, var) {
  d <- d[is.finite(d[[dc_col(var)]]) & is.finite(d$relshift), ]
  d <- d[order(-d$tot26), ]
  sc <- make_scale(d$relshift, "relative")
  ind <- d$challenger_type == "IND"
  if (var == "fight") {
    set.seed(1); x <- d$fight + stats::runif(nrow(d), -0.3, 0.3)
    extra <- ifelse(d$fight == 1, paste0("<br>", d$fight_text), "")
  } else {
    x <- d$rate_change
    extra <- paste0("<br>", htmltools::htmlEscape(d$main_utility), ": ", sprintf("%.1f", d$rate24), "&cent; to ",
                    sprintf("%.1f", d$rate25), "&cent; per kWh (", sprintf("%+.1f%%", d$rate_change), ")")
  }
  txt <- paste0("<b>", htmltools::htmlEscape(d$county), ", ", d$state, "</b><br>vs. state <b>",
                rel_dir(d$relshift, ind), "</b>", extra)
  ry <- range(d$relshift) + c(-1, 1) * 0.04 * diff(range(d$relshift))
  p <- plot_ly() |>
    add_trace(x = x, y = d$relshift, type = "scatter", mode = "markers", text = txt, hoverinfo = "text",
              marker = list(color = sc$col(d$relshift), size = point_size(d$tot26), sizemode = "diameter",
                            opacity = 0.9, line = list(color = "rgba(31,29,26,0.35)", width = 0.5)))
  if (var == "fight") {
    m <- vapply(0:1, function(g) with(d[d$fight == g, ], if (length(relshift)) stats::weighted.mean(relshift, tot26) else NA_real_), 1)
    for (g in 0:1) if (is.finite(m[g + 1]))
      p <- add_trace(p, x = c(g - 0.38, g + 0.38), y = rep(m[g + 1], 2), type = "scatter", mode = "lines",
                     hoverinfo = "skip", line = list(color = RWB$ink, width = 2.5))
    xa <- list(range = c(-0.6, 1.6), tickmode = "array", tickvals = 0:1,
               ticktext = c("No local fight", "Local data center fight"))
  } else {
    fit <- stats::lm(relshift ~ rate_change, d, weights = d$tot26)
    xs <- seq(min(x), max(x), length.out = 50)
    p <- add_trace(p, x = xs, y = stats::predict(fit, data.frame(rate_change = xs)), type = "scatter",
                   mode = "lines", hoverinfo = "skip", line = list(color = RWB$ink, width = 2))
    rx <- range(x) + c(-1, 1) * 0.03 * diff(range(x))
    xa <- c(list(range = rx), axis_ticks(rx, function(t) sprintf("%+.0f%%", t)))
  }
  p |>
    rwb_plotly_layout(xaxis = xa, yaxis = c(list(range = ry), axis_ticks(ry, function(t) rel_lab(t)))) |>
    plotly::layout(showlegend = FALSE, shapes = list(list(type = "line", y0 = 0, y1 = 0, x0 = 0, x1 = 1, xref = "paper",
      layer = "below", line = list(color = RWB$soft, width = 1, dash = "dot")))) |>
    plotly::config(displaylogo = FALSE, modeBarButtonsToRemove = list("lasso2d", "select2d"))
}
