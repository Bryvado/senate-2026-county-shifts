# Alaska tab: ranked-choice count and ticket splitting from the state's cast
# vote records (data-raw/07_alaska_cvr.py writes the three CSVs read here).

ak_short <- function(x) {
  x <- sub("^Sullivan, Daniel J\\. Jr\\.$", "Daniel J. Sullivan Jr.", x)
  x <- sub("^Sullivan, Dan S\\.$", "Dan Sullivan", x)
  x <- sub("^Peltola, Mary$", "Mary Peltola", x)
  sub("^Heikes, Gerald L\\.$", "Gerald Heikes", x)
}
ak_party <- c("Mary Peltola" = "D", "Dan Sullivan" = "R", "Gerald Heikes" = "R",
              "Daniel J. Sullivan Jr." = "", "Write-in" = "")

load_ak_cvr <- function(dir = "data") {
  f <- file.path(dir, c("ak_rcv_rounds.csv", "ak_rcv_flows.csv", "ak_hd_cvr.csv"))
  if (!all(file.exists(f))) return(NULL)
  r <- lapply(f, read.csv, stringsAsFactors = FALSE)
  names(r) <- c("rounds", "flows", "hd")
  r$rounds$candidate <- ak_short(r$rounds$candidate)
  r$flows$first_choice <- ak_short(r$flows$first_choice)
  r$flows$final_round <- ak_short(r$flows$final_round)
  r
}

pct1 <- function(x) sprintf("%.1f%%", 100 * x)

# Title and one-line summary of the count
ak_rcv_final <- function(ak) {
  r <- ak$rounds; n <- max(r$round)
  rn <- r[r$round == n & r$candidate != "Inactive ballots", ]
  rn <- rn[order(-rn$votes), ]
  list(n = n, rn = rn, share = rn$votes / sum(rn$votes))
}
ak_rcv_title <- function(ak) {
  f <- ak_rcv_final(ak)
  sprintf("%s won the final round %.1f to %.1f", sub(".* ", "", f$rn$candidate[1]),
          100 * f$share[1], 100 * f$share[2])
}
ak_rcv_text <- function(ak) {
  r <- ak$rounds; f <- ak_rcv_final(ak)
  r1 <- r[r$round == 1 & r$candidate != "Inactive ballots", ]
  s1 <- r1$votes / sum(r1$votes); names(s1) <- r1$candidate
  sprintf("First choices: %s %s, %s %s.",
          f$rn$candidate[1], pct1(s1[f$rn$candidate[1]]), f$rn$candidate[2], pct1(s1[f$rn$candidate[2]]))
}

# First choice (left) to final round (right)
ak_sankey <- function(ak) {
  f <- ak$flows
  left <- unique(f$first_choice[order(-ave(f$ballots, f$first_choice, FUN = sum))])
  right <- c("Mary Peltola", "Dan Sullivan", "Inactive ballots")
  tot_l <- tapply(f$ballots, f$first_choice, sum)[left]
  tot_r <- tapply(f$ballots, f$final_round, sum)[right]
  fmt <- function(n) format(n, big.mark = ",")
  lab_l <- paste0(left, ifelse(ak_party[left] != "", paste0(" (", ak_party[left], ")"), ""), "  ", fmt(tot_l))
  lab_r <- paste0(right, "  ", fmt(tot_r))
  col_of <- function(nm) ifelse(nm == "Mary Peltola", RWB$dem,
                         ifelse(nm %in% c("Dan Sullivan", "Gerald Heikes"), RWB$rep,
                         ifelse(nm == "Inactive ballots", RWB$nodata, RWB$other)))
  alpha <- function(hex, a) sprintf("rgba(%d,%d,%d,%.2f)", strtoi(substr(hex, 2, 3), 16),
                                    strtoi(substr(hex, 4, 5), 16), strtoi(substr(hex, 6, 7), 16), a)
  src <- match(f$first_choice, left) - 1
  tgt <- match(f$final_round, right) - 1 + length(left)
  hover <- sprintf("%s first → %s in the final round<br>%s ballots (%s of %s's)",
                   f$first_choice, f$final_round, fmt(f$ballots),
                   pct1(f$ballots / tot_l[f$first_choice]), f$first_choice)
  plot_ly(type = "sankey", arrangement = "fixed", valueformat = ",d",
          node = list(label = c(lab_l, lab_r), pad = 14, thickness = 14,
                      color = c(col_of(left), col_of(right)), line = list(color = RWB$paper, width = 0),
                      hovertemplate = "%{label}<extra></extra>"),
          link = list(source = src, target = tgt, value = f$ballots,
                      color = alpha(col_of(f$final_round), 0.35),
                      customdata = hover, hovertemplate = "%{customdata}<extra></extra>"),
          textfont = list(family = SANS, size = 12, color = RWB$ink)) |>
    plotly::layout(paper_bgcolor = RWB$paper, font = list(family = SANS, color = RWB$ink, size = 12),
                   margin = list(l = 8, r = 8, t = 24, b = 8),
                   annotations = list(
                     list(x = 0, y = 1.04, xref = "paper", yref = "paper", text = "First choice", showarrow = FALSE,
                          xanchor = "left", font = list(family = SANS, size = 12, color = RWB$soft)),
                     list(x = 1, y = 1.04, xref = "paper", yref = "paper", text = "Final round", showarrow = FALSE,
                          xanchor = "right", font = list(family = SANS, size = 12, color = RWB$soft))),
                   hoverlabel = list(bgcolor = "#FFFFFF", bordercolor = RWB$rule,
                                     font = list(family = SANS, color = RWB$ink, size = 12))) |>
    plotly::config(displaylogo = FALSE)
}

# Ticket splitting by house district
ak_split_data <- function(ak) {
  h <- ak$hd[grepl("^AK-HD[0-3][0-9]$|^AK-HD40$", ak$hd$fips), ]
  h$n_pair <- h$gov_DD + h$gov_DR + h$gov_RD + h$gov_RR
  h$split <- (h$gov_DR + h$gov_RD) / h$n_pair
  h$d_to_r <- h$gov_DR / (h$gov_DD + h$gov_DR)     # Peltola-side voters who picked a Republican for governor
  h$r_to_d <- h$gov_RD / (h$gov_RD + h$gov_RR)     # Republican-side voters who picked Kreiss-Tomkins
  h$margin <- 100 * (h$final_D - h$final_R) / (h$final_D + h$final_R)
  h$name <- paste("House District", as.integer(sub("AK-HD", "", h$fips)))
  h
}

ak_split_text <- function(ak) {
  h <- ak$hd
  s <- function(a, b) sum(h[[a]]) / (sum(h[[a]]) + sum(h[[b]]))
  sprintf(paste("Statewide, %s of first-choice Peltola voters ranked a Republican first for governor,",
                "and %s of first-choice Republican Senate voters ranked Kreiss-Tomkins first."),
          pct1(s("gov_DR", "gov_DD")), pct1(s("gov_RD", "gov_RR")))
}

ak_split_plot <- function(ak) {
  h <- ak_split_data(ak)
  sc <- make_scale(h$margin, "margin")
  txt <- sprintf(paste0("<b>%s</b><br>Senate final round %s<br>Split Senate and governor: %s of ballots",
                        "<br>Peltola voters, Republican for governor: %s<br>Republican Senate voters, Kreiss-Tomkins: %s",
                        "<br>%s ballots"),
                 h$name, lab_margin(h$margin), pct1(h$split), pct1(h$d_to_r), pct1(h$r_to_d),
                 format(h$ballots, big.mark = ","))
  rx <- range(h$margin) + c(-1, 1) * 0.04 * diff(range(h$margin))
  ry <- c(0, max(h$split) * 1.08)
  plot_ly() |>
    add_trace(x = h$margin, y = h$split, type = "scatter", mode = "markers", text = txt, hoverinfo = "text",
              marker = list(color = sc$col(h$margin), size = point_size(h$ballots), sizemode = "diameter",
                            opacity = 0.95, line = list(color = "rgba(31,29,26,0.45)", width = 0.6))) |>
    add_trace(x = h$margin, y = h$split, type = "scatter", mode = "text", hoverinfo = "skip",
              text = sub("House District ", "", h$name), textposition = "top center",
              textfont = list(family = SANS, size = 10, color = RWB$soft)) |>
    rwb_plotly_layout(xaxis = c(list(range = rx), axis_ticks(rx, rwb_lab)),
                      yaxis = c(list(range = ry), axis_ticks(ry, function(t) paste0(round(100 * t), "%")))) |>
    plotly::layout(shapes = list(list(type = "line", x0 = 0, x1 = 0, y0 = 0, y1 = 1, yref = "paper",
                                      layer = "below", line = list(color = RWB$soft, width = 1, dash = "dot")))) |>
    plotly::config(displaylogo = FALSE, modeBarButtonsToRemove = list("lasso2d", "select2d"))
}

# Alaska district map title: how many house districts moved toward the challenger
ak_map_title <- function(d) {
  n <- sum(d$shift > 0)
  if (n == nrow(d)) "Every Alaska district moved toward Peltola"
  else sprintf("%d of %d Alaska districts moved toward Peltola", n, nrow(d))
}
