# The two story chapters between The wave and the explore tabs:
#   What explains it: how much of the gap between each county and its own state
#     each county trait explains, against both baselines (the answer differs).
#   The 2024 reversal: counties grouped by Hispanic share, followed across the last
#     Senate race, the 2024 president and 2026.
# Both use the Democratic-challenger races only, so the margins mean the same thing.

EXPLAIN_VARS <- c(turnout = "Turnout change", rucc = "Urban-rural class", college = "College degree share",
                  income = "Median household income", black_cvap = "Black share of eligible voters",
                  hisp_cvap = "Hispanic share of eligible voters", rate_change = "Power bill change, 2024-25")
# Short names for the title: what a county with more of the trait did against its state
EXPLAIN_NOUN <- c(turnout = "Higher-turnout counties", rucc = "Rural counties", college = "College-educated counties",
                  income = "Higher-income counties", black_cvap = "Black-majority counties",
                  hisp_cvap = "Hispanic counties", rate_change = "Counties with bigger power bill increases")

# One row per trait and baseline: vote-weighted R-squared of Shift vs. state on the trait
explain_data <- function(panel, keep) {
  out <- list()
  for (b in c("sen", "pres")) {
    d <- with_baseline(panel, b)
    d <- d[d$challenger_type == "DEM" & is.finite(d$relshift) & keep(d), ]
    for (v in names(EXPLAIN_VARS)) {
      if (is.null(d[[v]])) next
      x <- suppressWarnings(as.numeric(as.character(d[[v]])))
      ok <- is.finite(x)
      if (sum(ok) < 20 || length(unique(x[ok])) < 3) next
      fit <- stats::lm(d$relshift[ok] ~ x[ok], weights = d$tot26[ok])
      # Direction in plain units: the gap between a county at the 90th and the 10th percentile
      q <- stats::quantile(x[ok], c(0.1, 0.9))
      out[[length(out) + 1]] <- data.frame(
        base = b, var = v, label = EXPLAIN_VARS[[v]], r2 = 100 * summary(fit)$r.squared,
        gap = unname(stats::coef(fit)[2] * diff(q)), n = sum(ok))
    }
  }
  if (!length(out)) return(NULL)
  do.call(rbind, out)
}

explain_title <- function(e) {
  if (is.null(e)) return("Too few counties in view")
  top <- function(b) { x <- e[e$base == b, ]; x[which.max(x$r2), ] }
  s <- top("sen"); p <- top("pres")
  say <- function(r) paste(EXPLAIN_NOUN[[r$var]], if (r$gap >= 0) "beat their state" else "trailed their state")
  if (identical(s$var, p$var)) return(paste(say(s), "against both baselines"))
  paste0(say(s), " against the last Senate race. ", sub("^(\\w)", "\\U\\1", say(p), perl = TRUE), " against 2024.")
}

explain_key <- function() {
  div(class = "rwb-legend",
      span(class = "key-dot", style = sprintf("background:%s;border:1.5px solid %s", RWB$paper, RWB$soft)),
      span("Against the last Senate race"),
      span(class = "key-dot", style = sprintf("background:%s", RWB$accent[1])),
      span("Against 2024 president"))
}

explain_plot <- function(e) {
  ord <- stats::aggregate(r2 ~ label, e, max)
  lv <- ord$label[order(ord$r2)]
  e$y <- factor(e$label, levels = lv)
  s <- e[e$base == "sen", ]; p <- e[e$base == "pres", ]
  dir_txt <- function(r) {
    sprintf("<b>%s</b><br>Against %s: explains %.0f%% of the gap<br>%s: %s pts vs. state",
            r$label, if (r$base == "sen") "the last Senate race" else "2024 president", r$r2,
            if (r$var == "rucc") "Most rural vs. most urban" else "Top vs. bottom tenth", rel_lab(r$gap, 1))
  }
  txt <- function(d) vapply(seq_len(nrow(d)), function(i) dir_txt(d[i, ]), character(1))
  segs <- lapply(levels(e$y), function(l) {
    r <- e$r2[e$y == l]
    list(type = "line", x0 = min(r), x1 = max(r), y0 = l, y1 = l, layer = "below",
         line = list(color = RWB$rule, width = 3))
  })
  rx <- c(-0.025, 1.12) * max(5, max(e$r2))
  plot_ly(source = "explain") |>
    add_trace(data = s, x = ~r2, y = ~y, customdata = paste(s$var, "sen"), type = "scatter", mode = "markers",
              text = txt(s), hoverinfo = "text",
              marker = list(color = RWB$paper, size = 12, line = list(color = RWB$soft, width = 2))) |>
    add_trace(data = p, x = ~r2, y = ~y, customdata = paste(p$var, "pres"), type = "scatter", mode = "markers",
              text = txt(p), hoverinfo = "text",
              marker = list(color = RWB$accent[1], size = 12, line = list(color = RWB$ink, width = 0.6))) |>
    rwb_plotly_layout(xaxis = c(list(range = rx, title = list(text = "Share of each county's gap from its state explained",
                                                              font = list(family = SANS, size = 12, color = RWB$soft))),
                                axis_ticks(rx, function(t) paste0(t, "%"))),
                      yaxis = list(tickfont = list(family = SANS, size = 13, color = RWB$ink), gridcolor = RWB$mid)) |>
    plotly::layout(shapes = segs, margin = list(l = 200, r = 16, t = 8, b = 48), clickmode = "event") |>
    plotly::config(displaylogo = FALSE, modeBarButtonsToRemove = list("lasso2d", "select2d"))
}

# --- The 2024 reversal ------------------------------------------------------------
HISP_GROUPS <- c("Under 5% Hispanic", "5-20% Hispanic", "20-50% Hispanic", "Majority Hispanic")

reversal_data <- function(d) {
  d <- d[d$challenger_type == "DEM" & is.finite(d$m_sen) & is.finite(d$m_pres24) & is.finite(d$m26) &
           is.finite(d$hisp_cvap), ]
  if (!nrow(d)) return(NULL)
  d$grp <- cut(d$hisp_cvap, c(-Inf, 5, 20, 50, Inf), labels = HISP_GROUPS, right = FALSE)
  out <- do.call(rbind, lapply(split(d, d$grp, drop = TRUE), function(x) data.frame(
    grp = as.character(x$grp[1]), n = nrow(x),
    sen = sum(x$m_sen * x$tot_sen) / sum(x$tot_sen),
    pres = sum(x$m_pres24 * x$tot_pres24) / sum(x$tot_pres24),
    now = 100 * (sum(x$d26) - sum(x$r26)) / sum(x$tot26))))
  out <- out[out$n >= 3, ]
  if (nrow(out) < 2) return(NULL)
  out$grp <- factor(out$grp, levels = HISP_GROUPS)
  out[order(out$grp), ]
}

reversal_title <- function(r, state) {
  if (is.null(r)) return("Too few counties with all three elections")
  hi <- r[nrow(r), ]; lo <- r[1, ]
  who <- if (hi$grp == "Majority Hispanic") "Majority-Hispanic counties" else paste0("Counties ", sub(" Hispanic", "", hi$grp), " Hispanic")
  where <- if (state == "ALL") "" else paste0(STATE_NAMES[[state]], " ")
  dip <- hi$sen - hi$pres; back <- hi$now - hi$pres
  if (nchar(where)) who <- sub("^(\\w)", "\\L\\1", who, perl = TRUE)
  if (dip <= 0) return(sprintf("%s%s swung %s from 2024", where, who, lab_shift(back, 0)))
  ratio <- back / (lo$now - lo$pres)
  how <- if (!is.finite(ratio) || ratio < 1.5) sprintf("%.0f points", back)
         else if (ratio < 2) "nearly twice as far as the rest"
         else if (ratio < 2.25) "twice as far as the rest"
         else sprintf("%.1f times as far as the rest", ratio)
  sprintf("%s%s swung right in 2024, then back %s", where, who, how)
}

reversal_plot <- function(r) {
  xs <- c("Last Senate race", "2024 president", "2026 Senate")
  cols <- RWB$metric[c(2, 3, 4, 5)][match(as.character(r$grp), HISP_GROUPS)]
  p <- plot_ly(source = "reversal")
  for (i in seq_len(nrow(r))) {
    y <- c(r$sen[i], r$pres[i], r$now[i])
    txt <- paste0("<b>", r$grp[i], "</b> (", r$n[i], " counties)<br>", xs, ": ", rwb_lab(y, 1))
    p <- add_trace(p, x = xs, y = y, type = "scatter", mode = "lines+markers", text = txt, hoverinfo = "text",
                   line = list(color = cols[i], width = if (i == nrow(r)) 4 else 2.5),
                   marker = list(color = cols[i], size = 9, line = list(color = RWB$paper, width = 1)))
  }
  ry <- range(c(r$sen, r$pres, r$now)); ry <- ry + c(-0.08, 0.08) * diff(ry)
  ann <- lapply(seq_len(nrow(r)), function(i) list(
    x = xs[3], y = r$now[i], xanchor = "left", xshift = 10, showarrow = FALSE,
    text = sprintf("%s <b>%s</b>", r$grp[i], rwb_lab(r$now[i])),
    font = list(family = SANS, size = 12, color = RWB$ink)))
  p |>
    rwb_plotly_layout(xaxis = list(type = "category", categoryorder = "array", categoryarray = xs,
                                   tickfont = list(family = SANS, size = 13, color = RWB$ink)),
                      yaxis = c(list(range = ry), axis_ticks(ry, rwb_lab))) |>
    plotly::layout(annotations = ann, margin = list(l = 48, r = 190, t = 8, b = 36),
                   shapes = list(list(type = "line", x0 = 0, x1 = 1, xref = "paper", y0 = 0, y1 = 0, layer = "below",
                                      line = list(color = RWB$soft, width = 1, dash = "dot")))) |>
    plotly::config(displaylogo = FALSE, modeBarButtonsToRemove = list("lasso2d", "select2d"))
}
