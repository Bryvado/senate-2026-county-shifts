# County shifts in the 2026 Senate races
# GWU Data Visualization final project (Shiny app track)
#
# The app only filters and draws. Every join and calculation happens ahead of
# time in data-raw/ (see the repo README), which writes data/panel.rds,
# data/counties.rds, data/states.rds and data/build_info.csv.
#
# Layout: one fixed screen, no tabs, no scrolling, no explanatory text (each
# chart's (i) opens how to read it). The states chart on the left; on the right
# the county map, then R-squared by trait and margin by Hispanic share. State, Compare with and Filters drive every chart.
# Alaska's ballot charts take the states chart's place when Alaska is picked.

suppressPackageStartupMessages({
  library(shiny); library(bslib); library(leaflet); library(plotly)
  library(DT); library(dplyr); library(sf)
})
source("R/theme_rwb.R", local = TRUE)
source("R/helpers.R", local = TRUE)
source("R/alaska.R", local = TRUE)
source("R/datacenters.R", local = TRUE)
source("R/story.R", local = TRUE)

# --- Data: read once per process, shared by every viewer ---------------------
panel <- readRDS("data/panel.rds")
counties <- readRDS("data/counties.rds")
states_outline <- readRDS("data/states.rds")
build_info <- read.csv("data/build_info.csv", stringsAsFactors = FALSE)
panel <- load_dc(panel, "data")   # county power bill change, when built
ak_cvr <- load_ak_cvr("data")   # Alaska cast vote record tables (NULL if not built)

race_states <- sort(unique(panel$state))
counties <- counties[counties$state %in% race_states, ]
# Alaska house districts (data-raw/05_alaska_districts.R) replace its boroughs
has_ak_map <- file.exists("data/ak_districts.rds")
if (has_ak_map) {
  ak <- readRDS("data/ak_districts.rds")
  counties <- rbind(counties[counties$state != "AK", ], ak[, names(counties)])
}
# Centroids for the shift arrows (a point inside each county)
s2_was <- suppressMessages(sf::sf_use_s2(FALSE))
centroids <- suppressWarnings(st_coordinates(st_point_on_surface(st_geometry(counties))))
invisible(suppressMessages(sf::sf_use_s2(s2_was)))
county_pts <- list(lat = centroids[, 2], lng = centroids[, 1])
state_bbox <- lapply(split(counties, counties$state), function(s) as.numeric(st_bbox(s)))
has_demo <- !all(is.na(panel$hisp_cvap))

state_choices <- c("All states" = "ALL", setNames(race_states, STATE_NAMES[race_states]))
demo_choices <- c("Urban-rural class" = "rucc",
                  "Hispanic share of eligible voters" = "hisp_cvap",
                  "Black share of eligible voters" = "black_cvap",
                  "White share of eligible voters" = "white_cvap",
                  "College degree share" = "college",
                  "Median household income" = "income")
DEMO_AXIS <- c(m_base = "baseline margin", turnout = "change in votes cast", rucc = "urban-rural class", hisp_cvap = "Hispanic share of eligible voters",
               black_cvap = "Black share of eligible voters", white_cvap = "White share of eligible voters",
               college = "college degree share", income = "median household income")
demo_choices <- demo_choices[vapply(demo_choices, function(v) any(!is.na(panel[[v]])), logical(1)) | !has_demo]
ACROSS_CHOICES <- c("Last result (baseline margin)" = "m_base", "Turnout change" = "turnout", demo_choices,
                    if (!is.null(panel$rate_change)) c("Power bill change, 2024-25" = "bills"))

MEASURES <- c("Shift" = "shift", "Shift vs. state" = "relshift",
              "R share change" = "rshare", "Turnout change" = "turnout")
BASE_CHOICES <- c("vs. 2024 president" = "pres", "vs. last Senate race" = "sen")
BASEMAP <- "light_nolabels"   # the basemap menu is gone; set_basemap() still takes any BASEMAPS id

# --- UI ------------------------------------------------------------------------
theme <- bs_theme(
  version = 5, bg = RWB$paper, fg = RWB$ink, primary = RWB$accent[1],
  secondary = RWB$soft, border_color = RWB$rule,
  base_font = font_collection("IBM Plex Sans Condensed", "Arial Narrow", "sans-serif"),
  heading_font = font_collection("Source Serif 4", "Georgia", "serif"),
  font_scale = 0.95, "border-radius" = "2px", "card-border-radius" = "2px"
)

APP_TITLE <- "County shifts in the 2026 Senate races"
APP_DESC <- "How every county moved in the 2026 U.S. Senate races, compared with the last race for each seat and with the 2024 presidential vote."
busy <- if (exists("useBusyIndicators", asNamespace("shiny"))) shiny::useBusyIndicators() else NULL

# The whole app is one screen: four charts and the controls that drive them.
# No chart carries prose about what it shows; the talk does that.
filters_ui <- tagList(
  selectInput("min_votes", "Counties with at least",
              c("Any number of votes" = 0, "1,000 votes" = 1000, "5,000 votes" = 5000,
                "25,000 votes" = 25000, "100,000 votes" = 1e5)),
  checkboxInput("firm_only", "Certified and official results only", FALSE),
  selectInput("seats", "Seats", c("All seats" = "all", "Open seats" = "open",
                                   "Incumbent ran (incl. appointed)" = "inc")),
  checkboxInput("include_ind", "Include the independent races (ID MT NE SD)", FALSE)
)
topbar <- div(
  class = "topbar",
  h1(class = "app-title", APP_TITLE),
  div(class = "topbar-controls",
      selectInput("state", NULL, state_choices, selected = "ALL", width = "180px"),
      radioButtons("baseline", NULL, BASE_CHOICES, selected = "pres", inline = TRUE),
      popover(
        tags$button(type = "button", class = "btn-filters", uiOutput("filter_label", inline = TRUE)),
        filters_ui, title = "Filters", placement = "bottom"),
      actionLink("about", "Sources", class = "about-link"))
)

# A conditionalPanel that holds a chart has to pass the card's height down to it
fill_panel <- function(condition, ...) {
  htmltools::bindFillRole(conditionalPanel(condition, class = "fill-panel", ...), container = TRUE, item = TRUE)
}

# How to read each chart lives behind its (i), so the screen carries only marks and measures
info_btn <- function(id) actionLink(id, NULL, icon = icon("circle-info"), class = "info-btn",
                                    `aria-label` = "How to read this chart")

# A chart card: title and legend from the server, tools pinned top right, then the marks
chart_card <- function(head, plot, info = NULL, controls = NULL, area = NULL) {
  card(class = paste("chart-card", area),
       card_body(class = "chart-body", fillable = TRUE, gap = 0,
                 div(class = "chart-tools", controls, if (!is.null(info)) info_btn(info)),
                 head, plot))
}

wave_card <- htmltools::bindFillRole(div(
  class = "area-wave",
  fill_panel(if (is.null(ak_cvr)) "true" else "input.state !== 'AK'",
             chart_card(uiOutput("states_head"), plotlyOutput("states_plot", height = "100%"), info = "info_states")),
  if (!is.null(ak_cvr)) fill_panel("input.state === 'AK'", chart_card(
    uiOutput("ak_head"), plotlyOutput("ak_plot", height = "100%"),
    controls = radioButtons("ak_view", NULL, inline = TRUE,
                            c("Rounds" = "rcv", "Senate vs. governor" = "split"))))),
  container = TRUE, item = TRUE)

map_card <- chart_card(
  uiOutput("map_head"), leafletOutput("map", height = "100%"), info = "info_map", area = "area-map",
  controls = radioButtons("map_style", NULL, c("Shift" = "arrows", "vs. state" = "fill"), inline = TRUE))

# Fixed proportions, no scrolling: 30% of the width for the states, the map gets
# 58% of the height on the right, and the two smaller charts split what is left
ui <- function(request) page_fillable(
  title = APP_TITLE,
  lang = "en",
  theme = theme,
  padding = c(0, 12, 10, 12),
  gap = 6,
  tags$head(
    tags$meta(name = "description", content = APP_DESC),
    tags$meta(property = "og:title", content = APP_TITLE),
    tags$meta(property = "og:description", content = APP_DESC),
    tags$meta(property = "og:type", content = "website"),
    tags$link(rel = "stylesheet", href = FONT_LINK),
    tags$link(rel = "stylesheet", href = "app.css"),
    tags$script(src = "restyle.js")),
  busy,
  topbar,
  htmltools::bindFillRole(div(
    class = "board",
    wave_card,
    map_card,
    chart_card(uiOutput("explain_head"), plotlyOutput("explain_plot", height = "100%"),
               info = "info_explain", area = "area-explain"),
    chart_card(uiOutput("reversal_head"), plotlyOutput("reversal_plot", height = "100%"),
               info = "info_reversal", area = "area-reversal")),
    container = FALSE, item = TRUE)
)

# --- Server ----------------------------------------------------------------------
server <- function(input, output, session) {

  # Filters live in a popover, so their inputs only exist once it has opened
  opt <- function(x, default) if (is.null(x)) default else x
  min_votes <- reactive(as.numeric(opt(input$min_votes, 0)))
  firm_only <- reactive(isTRUE(input$firm_only))
  seats <- reactive(opt(input$seats, "all"))
  include_ind <- reactive(isTRUE(input$include_ind))
  st_prefix <- function(st, what) if (st == "ALL") what else paste0(STATE_NAMES[[st]], ": ", tolower(what))
  # Shift vs. state compares each county with its own state's race, so it works for
  # the independent races too: the shaded map brings them in
  rel_on <- reactive(identical(input$map_style, "fill"))

  apply_filters <- function(d, state, ind = include_ind()) {
    if (state != "ALL") d <- d[d$state == state, ]
    else if (!ind) d <- d[!d$state %in% IND_STATES, ]
    d <- d[d$tot26 >= min_votes(), ]
    if (firm_only()) d <- d[d$tier != "backup", ]
    if (seats() == "open") d <- d[d$seat_status == "open", ]
    if (seats() == "inc") d <- d[d$seat_status != "open", ]
    d
  }

  # The counties on the map
  filtered <- reactive({
    apply_filters(with_baseline(panel, input$baseline), input$state, include_ind() || rel_on())
  }) |> bindCache(input$state, input$baseline, min_votes(), firm_only(), include_ind(), rel_on(), seats())

  # The States chart always shows every state, with the picked one in front
  all_states <- reactive({
    apply_filters(with_baseline(panel, input$baseline), "ALL")
  }) |> bindCache(input$baseline, min_votes(), firm_only(), include_ind(), seats())

  ind_view <- reactive(is_ind(input$state))
  measure <- reactive(if (rel_on()) "relshift" else "shift")

  measure_values <- reactive({
    d <- filtered()
    switch(measure(), shift = d$shift, turnout = d$turnout, rshare = d$rshare, relshift = d$relshift)
  })

  scale <- reactive({
    kind <- switch(measure(), shift = "shift", turnout = "change", rshare = "rshare", relshift = "relative")
    make_scale(measure_values(), kind)
  })

  output$filter_label <- renderUI({
    n <- sum(min_votes() > 0, firm_only(), seats() != "all", include_ind())
    if (n == 0) "Filters" else tagList("Filters ", span(class = "filter-count", n))
  })

  # --- Map ---------------------------------------------------------------------
  output$map <- renderLeaflet({
    leaflet(counties, options = leafletOptions(zoomSnap = 0.25, zoomDelta = 0.5,
                                               minZoom = 3, attributionControl = TRUE)) |>
      addMapPane("cartoLabels", zIndex = 450) |>   # labels sit above the county fills
      set_basemap(BASEMAP) |>
      addPolygons(layerId = ~fips, fillColor = RWB$nodata, fillOpacity = 0.8,
                  color = "#FFFFFF", weight = 0.3, opacity = 1, smoothFactor = 0.5,
                  highlightOptions = highlightOptions(weight = 1.5, color = RWB$ink,
                                                      bringToFront = TRUE)) |>
      addPolylines(data = states_outline, color = RWB$soft, weight = 0.8, opacity = 0.8,
                   options = pathOptions(interactive = FALSE)) |>
      fitBounds(-124.8, 24.5, -66.9, 49.4) |>
      htmlwidgets::onRender("function(el, x) { window.rwbMapReady(this); }")
  })

  observe({
    d <- filtered(); sc <- scale(); v <- measure_values()
    msg <- map_style(counties, panel, d, v, sc, input$state, input$baseline, measure(),
                     arrows = if (identical(input$map_style, "arrows")) county_pts)
    session$sendCustomMessage("rwb-restyle", msg)
  })

  # Nebraska gets a third baseline: Osborn's own 2024 race
  observeEvent(input$state, {
    if (input$state == "NE")
      updateRadioButtons(session, "baseline", selected = input$baseline, inline = TRUE,
                         choices = c(BASE_CHOICES, "vs. Osborn 2024" = "osborn"))
    else
      updateRadioButtons(session, "baseline", choices = BASE_CHOICES, inline = TRUE,
                         selected = if (input$baseline == "osborn") "sen" else input$baseline)
  }, ignoreInit = TRUE)

  # Alaska and Arkansas have no usable Senate baseline: switch them to 2024
  observeEvent(input$state, {
    if (input$state %in% c("AK", "AR") && input$baseline == "sen") {
      updateRadioButtons(session, "baseline", selected = "pres")
      showNotification(paste(STATE_NAMES[[input$state]], "has no usable Senate baseline, so it compares with the 2024 president."),
                       duration = 6, type = "message")
    }
  }, ignoreInit = TRUE)

  # Zoom to the picked state
  observeEvent(input$state, {
    b <- if (input$state == "ALL") c(-124.8, 24.5, -66.9, 49.4) else state_bbox[[input$state]]
    if (input$state == "AK") b <- c(-170, 52, -130, 71.5)
    leafletProxy("map") |> fitBounds(b[1], b[2], b[3], b[4])
  })

  pending_any <- reactive({
    st <- if (input$state == "ALL") unique(filtered()$state) else input$state
    any(build_info$units[build_info$state %in% st] < build_info$expected_units[build_info$state %in% st])
  })
  output$map_head <- renderUI({
    if (!rel_on())
      return(plot_head(st_prefix(input$state, "Shift"),
                       NULL, arrow_key(sc_arrow_max(filtered()$shift), ind = ind_view())))
    plot_head(st_prefix(input$state, "Shift vs. state"), NULL,
              legend_strip(scale(), legend_title(measure()), chal = chal_letter(filtered()),
                           pending = pending_any(), has_data = any(is.finite(measure_values()))))
  })

  # --- States --------------------------------------------------------------------
  output$states_head <- renderUI({
    s <- state_summary(all_states())
    plot_head("Margin", NULL, states_key(baseline_label(input$baseline, all_states())))
  })
  output$states_plot <- renderPlotly({
    s <- state_summary(all_states())
    validate(need(!is.null(s), "No states match the filters."))
    states_plot(s, focus = input$state) |> event_register("plotly_click")
  })
  observeEvent(event_data("plotly_click", source = "states"), {
    st <- event_data("plotly_click", source = "states")$customdata
    if (length(st) && st %in% race_states)
      updateSelectizeInput(session, "state", selected = if (identical(st, input$state)) "ALL" else st)
  })

  # --- What explains it: every trait, both baselines -------------------------------
  # A state too small to fit on its own keeps the national view, so the panel never goes blank
  explain_for <- function(st) {
    keep <- function(d) {
      k <- d$tot26 >= min_votes() & (!firm_only() | d$tier != "backup")
      if (st != "ALL") k <- k & d$state == st
      if (seats() == "open") k <- k & d$seat_status == "open"
      if (seats() == "inc") k <- k & d$seat_status != "open"
      k
    }
    explain_data(panel, keep)
  }
  explain_res <- reactive({
    e <- if (input$state != "ALL") explain_for(input$state)
    if (is.null(e)) list(e = explain_for("ALL"), st = "ALL") else list(e = e, st = input$state)
  }) |> bindCache(input$state, min_votes(), firm_only(), seats())
  output$explain_head <- renderUI(plot_head(
    paste0(if (explain_res()$st == "ALL") "" else paste0(STATE_NAMES[[explain_res()$st]], ": "),
           "R\u00b2 by county trait"), NULL, explain_key()))
  output$explain_plot <- renderPlotly({
    e <- explain_res()$e
    validate(need(!is.null(e), "Too few counties match the filters."))
    explain_plot(e) |> event_register("plotly_click")
  })
  # --- The 2024 reversal ---------------------------------------------------------
  reversal_for <- function(st) {
    d <- panel[panel$tot26 >= min_votes(), ]
    if (firm_only()) d <- d[d$tier != "backup", ]
    if (st != "ALL") d <- d[d$state == st, ]
    reversal_data(d)
  }
  reversal_res <- reactive({
    r <- if (input$state != "ALL") reversal_for(input$state)
    if (is.null(r)) list(r = reversal_for("ALL"), st = "ALL") else list(r = r, st = input$state)
  })
  output$reversal_head <- renderUI(plot_head(
    paste0(if (reversal_res()$st == "ALL") "" else paste0(STATE_NAMES[[reversal_res()$st]], ": "),
           "Margin by Hispanic share"), NULL, NULL))
  output$reversal_plot <- renderPlotly({
    r <- reversal_res()$r
    validate(need(!is.null(r), "Too few counties match the filters."))
    reversal_plot(r)
  })

  # --- Alaska ballots (cast vote records) ------------------------------------
  output$ak_head <- renderUI({
    req(ak_cvr)
    if (input$ak_view == "rcv")
      plot_head("Alaska ranked-choice rounds", NULL, NULL)
    else
      plot_head("Alaska Senate vs. governor split", NULL,
                legend_strip(make_scale(ak_split_data(ak_cvr)$margin, "margin"), "Final round"))
  })
  output$ak_plot <- renderPlotly({
    req(ak_cvr, input$state == "AK")
    if (input$ak_view == "rcv") ak_sankey(ak_cvr) else ak_split_plot(ak_cvr)
  })

  # --- How to read each chart, on click -----------------------------------------
  info_modal <- function(title, ...) showModal(modalDialog(
    title = title, easyClose = TRUE, footer = NULL, size = "m", div(class = "info-text", ...)))
  observeEvent(input$info_states, info_modal("Margin",
    p("One row per Senate race. Hollow dot: the comparison election. Solid dot: 2026. Diamond: open seat."),
    p("Margin is the Democrat (or independent) minus the Republican, as a share of all votes."),
    p("Click a row to pick that state.")))
  observeEvent(input$info_map, info_modal("Shift",
    p("Shift is a county's 2026 margin minus its margin in the comparison election."),
    p("Arrows lean left and blue toward the Democrat, right and red toward the Republican. Longer means a bigger shift."),
    p("vs. state subtracts the state's own swing. Teal beat its state, gold trailed it.")))
  observeEvent(input$info_explain, info_modal("R\u00b2 by county trait",
    p("How much of the gap between each county's shift and its state's swing one county trait accounts for (vote-weighted, within states)."),
    p("Solid dot: shift against the 2024 president. Hollow dot: against the last race for the seat.")))
  observeEvent(input$info_reversal, info_modal("Margin by Hispanic share",
    p("Counties grouped by Hispanic share of eligible voters (Census CVAP)."),
    p("Each line is one group's combined margin in the last Senate race, the 2024 president and 2026. The dark line is the most Hispanic group in view.")))

  output$sources <- renderDT(sources_table(build_info, panel), server = FALSE)
  observeEvent(input$about, showModal(modalDialog(
    title = NULL, size = "xl", easyClose = TRUE, footer = modalButton("Close"),
    div(class = "about-page", about_text(),
        h3(class = "plot-title", "Where each state's numbers come from"),
        div(class = "plot-sub", paste("Data built", build_info$built[1])),
        DTOutput("sources")))))

  # Every view has its own link: the address bar keeps the current settings
  BOOKMARKED <- c("state", "baseline", "map_style", "ak_view", "min_votes", "firm_only", "seats", "include_ind")
  observe({
    for (k in BOOKMARKED) input[[k]]
    setBookmarkExclude(setdiff(names(input), BOOKMARKED))
    session$doBookmark()
  })
  onBookmarked(function(url) updateQueryString(url))
}

shinyApp(ui, server, enableBookmarking = "url")
