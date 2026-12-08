# County shifts in the 2026 Senate races
# GWU Data Visualization final project (Shiny app track)
#
# The app only filters and draws. Every join and calculation happens ahead of
# time in data-raw/ (see the repo README), which writes data/panel.rds,
# data/counties.rds, data/states.rds and data/build_info.csv.
#
# Layout: the story in reading order (The wave, What explains it, The 2024
# reversal), then two places to explore (Map, Who moved), plus About. Alaska's ballot charts take the states chart's place on
# The swing when Alaska is picked. Only State and Compare with are global; every
# other control sits on the chart it changes.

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
BASE_CHOICES <- c("Last race for this seat" = "sen", "2024 president" = "pres")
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

# Global controls: the only two every chapter shares, plus a Filters popover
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
  div(class = "topbar-controls",
      selectInput("state", NULL, state_choices, selected = "ALL", width = "190px"),
      conditionalPanel("!['explain', 'reversal'].includes(input.tabs)", class = "seg-input",
          span(class = "seg-label", "Compare with"),
          radioButtons("baseline", NULL, BASE_CHOICES, inline = TRUE)),
      popover(
        tags$button(type = "button", class = "btn-filters", uiOutput("filter_label", inline = TRUE)),
        filters_ui, title = "Filters", placement = "bottom")),
  uiOutput("strip", class = "strip")
)

# A conditionalPanel that holds a chart has to pass the card's height down to it
fill_panel <- function(condition, ...) {
  htmltools::bindFillRole(conditionalPanel(condition, class = "fill-panel", ...), container = TRUE, item = TRUE)
}

chart_card <- function(..., controls = NULL, footer = NULL) {
  card(full_screen = TRUE, class = "chart-card",
       if (!is.null(controls)) card_header(class = "chart-controls", controls),
       card_body(class = "chart-body", fillable = TRUE, gap = 0, ...),
       if (!is.null(footer)) card_footer(class = "plot-caption", footer))
}

ui <- function(request) page_navbar(
  id = "tabs",
  title = tags$span(class = "app-title", APP_TITLE),
  window_title = APP_TITLE,
  lang = "en",
  theme = theme,
  fillable = TRUE,
  header = tagList(
    tags$head(
      tags$meta(name = "description", content = APP_DESC),
      tags$meta(property = "og:title", content = APP_TITLE),
      tags$meta(property = "og:description", content = APP_DESC),
      tags$meta(property = "og:type", content = "website"),
      tags$link(rel = "stylesheet", href = FONT_LINK),
      tags$link(rel = "stylesheet", href = "app.css"),
      tags$script(src = "restyle.js")),
    busy,
    conditionalPanel("input.tabs !== 'about'", topbar),
    uiOutput("tour_card")
  ),

  nav_panel(
    "The wave", value = "swing",
    uiOutput("headline"),
    fill_panel(if (is.null(ak_cvr)) "true" else "input.state !== 'AK'",
               chart_card(uiOutput("states_head"), plotlyOutput("states_plot", height = "100%"))),
    if (!is.null(ak_cvr)) fill_panel("input.state === 'AK'", chart_card(
      controls = radioButtons("ak_view", NULL, inline = TRUE,
                              c("Ranked-choice count" = "rcv", "Senate vs. governor" = "split")),
      uiOutput("ak_head"),
      plotlyOutput("ak_plot", height = "100%")))
  ),

  nav_panel(
    "What explains it", value = "explain",
    chart_card(footer = SOURCE_LINE, uiOutput("explain_head"), plotlyOutput("explain_plot", height = "100%"))
  ),

  nav_panel(
    "The 2024 reversal", value = "reversal",
    chart_card(footer = SOURCE_LINE, uiOutput("reversal_head"), plotlyOutput("reversal_plot", height = "100%"))
  ),

  nav_panel(
    "Map", value = "map",
    chart_card(
      controls = tagList(
        radioButtons("map_style", NULL, c("Arrows" = "arrows", "Shaded" = "fill"), inline = TRUE),
        conditionalPanel("input.map_style === 'fill'", class = "inline-panel",
                         radioButtons("measure", NULL, MEASURES, inline = TRUE))),
      footer = SOURCE_LINE,
      uiOutput("map_head"),
      leafletOutput("map", height = "100%"))
  ),

  nav_panel(
    "Who moved", value = "who",
    chart_card(
      controls = tagList(
        radioButtons("who_view", NULL, c("Chart" = "chart", "Table" = "table"), inline = TRUE),
        conditionalPanel("input.who_view === 'chart'", class = "inline-panel",
          div(class = "seg-input", span(class = "seg-label", "Across"),
              selectInput("across", NULL, ACROSS_CHOICES, width = "270px"))),
        conditionalPanel("input.who_view === 'chart' && !['m_base', 'turnout', 'rucc', 'bills'].includes(input.across)",
                         class = "inline-panel",
                         checkboxInput("homog", "Highlight counties where one group is 85% or more", FALSE)),
        conditionalPanel("input.who_view === 'table'", class = "inline-panel",
                         radioButtons("movers_dir", NULL, inline = TRUE,
                                      c("Toward the challenger" = "pos", "Toward Republicans" = "neg")))),
      fill_panel("input.who_view === 'chart'",
                       uiOutput("who_head"), plotlyOutput("who_plot", height = "100%")),
      fill_panel("input.who_view === 'table'",
                       uiOutput("movers_head"), DTOutput("movers")))
  ),

  nav_spacer(),
  nav_item(actionButton("tour_start", "Take the tour", class = "btn-tour")),
  nav_panel(
    "About", value = "about",
    div(class = "about-page",
        about_text(),
        h3(class = "plot-title", "Where each state's numbers come from"),
        div(class = "plot-sub", paste("Data built", build_info$built[1])),
        DTOutput("sources")))
)

# --- Server ----------------------------------------------------------------------
server <- function(input, output, session) {

  # Filters live in a popover, so their inputs only exist once it has opened
  opt <- function(x, default) if (is.null(x)) default else x
  min_votes <- reactive(as.numeric(opt(input$min_votes, 0)))
  firm_only <- reactive(isTRUE(input$firm_only))
  seats <- reactive(opt(input$seats, "all"))
  include_ind <- reactive(isTRUE(input$include_ind))
  # R share and Shift vs. state work for any challenger (vs. state compares each county
  # with its own state's race), so they bring the independent races in
  rshare_on <- reactive((identical(input$tabs, "map") && identical(input$map_style, "fill") &&
                           isTRUE(input$measure %in% c("rshare", "relshift"))) ||
                          (identical(input$tabs, "who") && identical(input$across, "bills")))

  apply_filters <- function(d, state) {
    if (state != "ALL") d <- d[d$state == state, ]
    else if (!include_ind() && !rshare_on()) d <- d[!d$state %in% IND_STATES, ]
    d <- d[d$tot26 >= min_votes(), ]
    if (firm_only()) d <- d[d$tier != "backup", ]
    if (seats() == "open") d <- d[d$seat_status == "open", ]
    if (seats() == "inc") d <- d[d$seat_status != "open", ]
    d
  }

  # The one reactive every county chart uses
  filtered <- reactive({
    apply_filters(with_baseline(panel, input$baseline), input$state)
  }) |> bindCache(input$state, input$baseline, min_votes(), firm_only(), include_ind(), rshare_on(), seats())

  # The States chart always shows every state, with the picked one in front
  all_states <- reactive({
    apply_filters(with_baseline(panel, input$baseline), "ALL")
  }) |> bindCache(input$baseline, min_votes(), firm_only(), include_ind(), rshare_on(), seats())

  ind_view <- reactive(is_ind(input$state))
  measure <- reactive(if (identical(input$map_style, "arrows")) "shift" else opt(input$measure, "shift"))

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

  # --- Headline: the full card on The swing, one line everywhere else ----------
  output$headline <- renderUI({
    headline_card(filtered(), input$state, input$baseline, min_votes(), firm_only(),
                  include_ind(), build_info)
  })
  output$strip <- renderUI({
    if (identical(input$tabs, "swing")) return(NULL)
    if (identical(input$tabs, "who") && identical(input$across, "bills"))
      return(if (input$state == "ALL") rel_strip(filtered()) else headline_strip(filtered(), input$state))
    if (rshare_on() && identical(input$measure, "relshift"))
      return(if (input$state == "ALL") rel_strip(filtered()) else headline_strip(filtered(), input$state))
    if (rshare_on()) return(rshare_strip(filtered(), input$state))
    headline_strip(filtered(), input$state, include_ind())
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
      addEasyButtonBar(
        easyButton(icon = "<b>US</b>", title = "Show the lower 48",
                   onClick = JS("function(btn, map) { map.fitBounds([[24.5, -124.8], [49.4, -66.9]]); }")),
        easyButton(icon = "<b>AK</b>", title = "Show Alaska",
                   onClick = JS("function(btn, map) { map.fitBounds([[52, -170], [71.5, -130]]); }"))) |>
      htmlwidgets::onRender("function(el, x) { window.rwbMapReady(this); }")
  })

  observe({
    d <- filtered(); sc <- scale(); v <- measure_values()
    msg <- map_style(counties, panel, d, v, sc, input$state, input$baseline, measure(),
                     arrows = if (identical(input$map_style, "arrows")) county_pts)
    session$sendCustomMessage("rwb-restyle", msg)
  })

  # Name the biggest mover in view, so the map has one thing to point at
  observe({
    req(identical(input$tabs, "map"))
    d <- filtered(); v <- measure_values()
    p <- leafletProxy("map") |> clearGroup("annot")
    ok <- which(is.finite(v))
    if (!length(ok)) return()
    k <- ok[which.max(abs(v[ok]))]; i <- match(d$fips[k], counties$fips)
    if (is.na(i)) return()
    ind <- d$challenger_type[k] == "IND"
    m <- measure()
    what <- switch(m, shift = "Biggest move", relshift = "Furthest from its state",
                   rshare = "Biggest R share change", turnout = "Biggest turnout change")
    val <- switch(m, turnout = pct_lab(v[k]), rshare = sprintf("%+.1f pts", v[k]),
                  relshift = paste(rel_dir(v[k], ind), "than its state"), lab_margin(v[k], ind))
    addLabelOnlyMarkers(p, lng = county_pts$lng[i], lat = county_pts$lat[i], group = "annot",
                        label = paste0(what, ": ", d$county[k], ", ", d$state[k], " ", val),
                        labelOptions = labelOptions(noHide = TRUE, direction = "right", className = "rwb-annot",
                                                    offset = c(6, 0)))
  })

  # Nebraska gets a third baseline: Osborn's own 2024 race
  observeEvent(input$state, {
    if (input$state == "NE")
      updateRadioButtons(session, "baseline", selected = input$baseline, inline = TRUE,
                         choices = c(BASE_CHOICES, "Osborn's 2024 race" = "osborn"))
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

  # Zoom to the picked state, also when it was picked before the map was first shown
  observeEvent(list(input$state, input$tabs), {
    req(identical(input$tabs, "map"))
    b <- if (input$state == "ALL") c(-124.8, 24.5, -66.9, 49.4) else state_bbox[[input$state]]
    if (input$state == "AK") b <- c(-170, 52, -130, 71.5)
    leafletProxy("map") |> fitBounds(b[1], b[2], b[3], b[4])
  })

  pending_any <- reactive({
    st <- if (input$state == "ALL") unique(filtered()$state) else input$state
    any(build_info$units[build_info$state %in% st] < build_info$expected_units[build_info$state %in% st])
  })
  output$map_head <- renderUI({
    if (identical(input$map_style, "arrows"))
      return(plot_head(arrow_title(filtered(), input$state), NULL,
                       arrow_key(sc_arrow_max(filtered()$shift), ind = ind_view())))
    plot_head(measure_title(measure(), input$state),
              measure_subtitle(measure(), input$baseline, filtered()),
              legend_strip(scale(), legend_title(measure()),
                           ind = ind_view() && measure() %in% c("shift"),
                           chal = chal_letter(filtered()),
                           pending = pending_any(),
                           has_data = any(is.finite(measure_values()))))
  })

  # --- States --------------------------------------------------------------------
  output$states_head <- renderUI({
    s <- state_summary(all_states())
    title <- if (is.null(s)) "How each state swung"
             else sprintf("%d of %d states swung toward the challenger", sum(s$swing > 0), nrow(s))
    plot_head(title, NULL, states_key(baseline_label(input$baseline, all_states())))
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
  explain_res <- reactive({
    keep <- function(d) {
      k <- d$tot26 >= min_votes() & (!firm_only() | d$tier != "backup")
      if (input$state != "ALL") k <- k & d$state == input$state
      if (seats() == "open") k <- k & d$seat_status == "open"
      if (seats() == "inc") k <- k & d$seat_status != "open"
      k
    }
    explain_data(panel, keep)
  }) |> bindCache(input$state, min_votes(), firm_only(), seats())
  output$explain_head <- renderUI(plot_head(explain_title(explain_res()), NULL, explain_key()))
  output$explain_plot <- renderPlotly({
    e <- explain_res()
    validate(need(!is.null(e), "Too few counties match. Pick all states or loosen the filters."))
    explain_plot(e) |> event_register("plotly_click")
  })
  # Click a dot to open that trait on Who moved, against that dot's baseline
  observeEvent(event_data("plotly_click", source = "explain"), {
    k <- strsplit(event_data("plotly_click", source = "explain")$customdata, " ")[[1]]
    v <- if (k[1] == "rate_change") "bills" else k[1]
    if (!v %in% ACROSS_CHOICES) return()
    updateRadioButtons(session, "baseline", selected = k[2])
    updateRadioButtons(session, "who_view", selected = "chart")
    updateSelectizeInput(session, "across", selected = v)
    nav_select("tabs", "who")
  })

  # --- The 2024 reversal ---------------------------------------------------------
  reversal_res <- reactive({
    d <- panel[panel$tot26 >= min_votes(), ]
    if (firm_only()) d <- d[d$tier != "backup", ]
    if (input$state != "ALL") d <- d[d$state == input$state, ]
    reversal_data(d)
  })
  output$reversal_head <- renderUI(plot_head(reversal_title(reversal_res(), input$state), NULL, NULL))
  output$reversal_plot <- renderPlotly({
    r <- reversal_res()
    validate(need(!is.null(r), "Too few counties with all three elections here. Pick all states or another state."))
    reversal_plot(r)
  })

  # --- Who moved: one scatter, the shift always up, the x variable picked ----
  who_data <- reactive({
    d <- filtered(); v <- input$across
    if (v == "bills") return(d[is.finite(d$relshift) & is.finite(d$rate_change), ])
    d[is.finite(d$shift) & is.finite(d[[v]]), ]
  })
  output$who_head <- renderUI({
    d <- who_data(); v <- input$across
    if (v == "bills")
      return(plot_head(dc_title(d),
                       tagList("Shift vs. state (up) by residential power price change, 2024 to 2025 (across).",
                               tags$br(), dc_fit_text(d)),
                       legend_strip(make_scale(d$relshift, "relative"), "Vs. state", chal = chal_letter(d))))
    homog <- isTRUE(input$homog) && !v %in% c("m_base", "turnout", "rucc")
    plot_head(demo_title(d, v),
              tagList(paste0("Margin shift (up) by ", if (v == "m_base") baseline_label(input$baseline, d) else DEMO_AXIS[[v]],
                             if (v == "m_base") " margin" else "", " (across)."),
                      tags$br(), demo_fit_text(d, v)),
              if (homog) highlight_key() else
                legend_strip(make_scale(d$shift, "shift"), "Shift", ind = ind_view()))
  })
  output$who_plot <- renderPlotly({
    v <- input$across
    validate(need(has_demo || v %in% c("m_base", "turnout", "bills"), paste(
      "Demographics are not built yet. Run data-raw/04_demographics.R on a computer that can reach census.gov,",
      "then data-raw/02_build_panel.R.")))
    d <- who_data()
    if (v == "bills") {
      validate(need(nrow(d) > 9, "Too few counties match. Loosen the filters."))
      return(dc_plot(d))
    }
    validate(need(nrow(d) > 2, "Too few counties match. Loosen the filters or pick the 2024 baseline."))
    demo_plot(d, v, names(ACROSS_CHOICES)[ACROSS_CHOICES == v],
              isTRUE(input$homog) && !v %in% c("m_base", "turnout", "rucc"), ind = ind_view())
  })
  output$movers_head <- renderUI(plot_head(
    if (input$movers_dir == "pos") "Biggest moves toward the challenger" else "Biggest moves toward Republicans", NULL, NULL))
  output$movers <- renderDT(movers_table(filtered(), input$movers_dir), server = FALSE)

  # --- Alaska ballots (cast vote records) ------------------------------------
  output$ak_head <- renderUI({
    req(ak_cvr)
    if (input$ak_view == "rcv")
      plot_head(ak_rcv_title(ak_cvr), ak_rcv_text(ak_cvr), NULL)
    else
      plot_head("Who split their ticket between Senate and governor",
                tagList("Share of ballots that split Senate and governor (up) by the Senate's final-round margin (across).",
                        tags$br(), ak_split_text(ak_cvr)),
                legend_strip(make_scale(ak_split_data(ak_cvr)$margin, "margin"), "Final round"))
  })
  output$ak_plot <- renderPlotly({
    req(ak_cvr, input$state == "AK")
    if (input$ak_view == "rcv") ak_sankey(ak_cvr) else ak_split_plot(ak_cvr)
  })

  output$sources <- renderDT(sources_table(build_info, panel), server = FALSE)

  # --- Guided tour: five steps that set the view and say what it shows ----------
  tour <- reactiveVal(0)
  TOUR <- list(
    list(tab = "swing", state = "ALL", baseline = "pres"),
    list(tab = "swing", state = "ME", baseline = "pres"),
    list(tab = "map", state = "ALL", baseline = "pres", map_style = "arrows"),
    list(tab = "explain", state = "ALL"),
    list(tab = "reversal", state = "ALL"),
    list(tab = "map", state = "TX", baseline = "pres", map_style = "fill", measure = "relshift"))
  go_step <- function(i) {
    st <- TOUR[[i]]; tour(i)
    if (!is.null(st$state)) updateSelectizeInput(session, "state", selected = st$state)
    if (!is.null(st$baseline)) updateRadioButtons(session, "baseline", selected = st$baseline)
    if (!is.null(st$map_style)) updateRadioButtons(session, "map_style", selected = st$map_style)
    if (!is.null(st$measure)) updateRadioButtons(session, "measure", selected = st$measure)
    if (!is.null(st$who_view)) updateRadioButtons(session, "who_view", selected = st$who_view)
    if (!is.null(st$across)) updateSelectizeInput(session, "across", selected = st$across)
    if (!is.null(st$ak_view)) updateRadioButtons(session, "ak_view", selected = st$ak_view)
    nav_select("tabs", st$tab)
  }
  observeEvent(input$tour_start, go_step(1))
  observeEvent(input$tour_next, if (tour() < length(TOUR)) go_step(tour() + 1) else tour(0))
  observeEvent(input$tour_back, if (tour() > 1) go_step(tour() - 1))
  observeEvent(input$tour_close, tour(0))
  output$tour_card <- renderUI({
    i <- tour(); if (i == 0) return(NULL)
    # Each step says where to look, and leaves the numbers to the chart on screen
    txt <- switch(i,
      "Each row is a Senate race. Hollow dot is 2024, solid dot is 2026. Almost every one moved left.",
      "The one that didn't: Maine. Collins lost, but she ran ahead of Trump.",
      "Same thing county by county. Each arrow is a county, and nearly all of them point left.",
      "So why did some counties move more than their state? Against 2020, rural counties lagged. Against 2024, Hispanic counties led. Turnout and income barely register. Click a dot to see the counties.",
      "These counties moved right in 2024. In 2026 they came back harder than anywhere else.",
      "In Texas you can see it on the map. The border counties beat the state's swing by the widest margin.")
    div(class = "tour-card", role = "region", `aria-label` = "Guided tour",
        div(class = "tour-step", sprintf("%d of %d", i, length(TOUR))),
        p(txt),
        div(class = "tour-buttons",
            if (i > 1) actionButton("tour_back", "Back", class = "btn-tour-sec"),
            actionButton("tour_next", if (i < length(TOUR)) "Next" else "Done", class = "btn-tour"),
            actionLink("tour_close", "Close")))
  })

  # Every view has its own link: the address bar keeps the current settings
  BOOKMARKED <- c("tabs", "state", "baseline", "map_style", "measure", "across", "who_view",
                  "movers_dir", "homog", "ak_view", "min_votes", "firm_only", "seats", "include_ind")
  observe({
    for (k in BOOKMARKED) input[[k]]
    setBookmarkExclude(setdiff(names(input), BOOKMARKED))
    session$doBookmark()
  })
  onBookmarked(function(url) updateQueryString(url))
}

shinyApp(ui, server, enableBookmarking = "url")
