# County shifts in the 2026 Senate races
# GWU Data Visualization final project (Shiny app track)
#
# The app only filters and draws. Every join and calculation happens ahead of
# time in data-raw/ (see the repo README), which writes data/panel.rds,
# data/counties.rds, data/states.rds and data/build_info.csv.
#
# Layout: four chapters in reading order (The swing, Map, then the county
# charts, Alaska) plus About. Only State and Compare with are global; every
# other control sits on the chart it changes.

suppressPackageStartupMessages({
  library(shiny); library(bslib); library(leaflet); library(plotly)
  library(DT); library(dplyr); library(sf)
})
source("R/theme_rwb.R", local = TRUE)
source("R/helpers.R", local = TRUE)
source("R/alaska.R", local = TRUE)

# --- Data: read once per process, shared by every viewer ---------------------
panel <- readRDS("data/panel.rds")
counties <- readRDS("data/counties.rds")
states_outline <- readRDS("data/states.rds")
build_info <- read.csv("data/build_info.csv", stringsAsFactors = FALSE)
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
DEMO_AXIS <- c(rucc = "urban-rural class", hisp_cvap = "Hispanic share of eligible voters",
               black_cvap = "Black share of eligible voters", white_cvap = "White share of eligible voters",
               college = "college degree share", income = "median household income")
demo_choices <- demo_choices[vapply(demo_choices, function(v) any(!is.na(panel[[v]])), logical(1)) | !has_demo]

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
      div(class = "seg-input",
          span(class = "seg-label", "Compare with"),
          radioButtons("baseline", NULL, BASE_CHOICES, inline = TRUE)),
      popover(
        tags$button(type = "button", class = "btn-filters", uiOutput("filter_label", inline = TRUE)),
        filters_ui, title = "Filters", placement = "bottom")),
  uiOutput("strip", class = "strip")
)

chart_card <- function(..., controls = NULL, footer = NULL) {
  card(full_screen = TRUE, class = "chart-card",
       if (!is.null(controls)) card_header(class = "chart-controls", controls),
       card_body(class = "chart-body", fillable = TRUE, gap = 0, ...),
       if (!is.null(footer)) card_footer(class = "plot-caption", footer))
}

ui <- page_navbar(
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
    conditionalPanel("input.tabs !== 'about' && input.tabs !== 'alaska'", topbar)
  ),

  nav_panel(
    "The swing", value = "swing",
    uiOutput("headline"),
    chart_card(uiOutput("states_head"), plotlyOutput("states_plot", height = "100%"))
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
    "Then vs. now", value = "then",
    chart_card(
      controls = radioButtons("scatter_kind", NULL, inline = TRUE,
                              c("2026 against the baseline" = "then", "Shift against turnout change" = "turnout")),
      uiOutput("scatter_head"), plotlyOutput("scatter", height = "100%"))
  ),

  nav_panel(
    "Demographics", value = "demo",
    chart_card(
      controls = tagList(
        selectInput("demo", NULL, demo_choices, width = "260px"),
        checkboxInput("homog", "Highlight counties where one group is 85% or more", FALSE)),
      uiOutput("demo_head"), plotlyOutput("demo_plot", height = "100%"))
  ),

  nav_panel(
    "Biggest movers", value = "movers",
    chart_card(
      controls = radioButtons("movers_dir", NULL, inline = TRUE,
                              c("Toward the challenger" = "pos", "Toward Republicans" = "neg")),
      DTOutput("movers"))
  ),

  if (!is.null(ak_cvr)) nav_panel(
    "Alaska", value = "alaska",
    chart_card(
      controls = radioButtons("ak_view", NULL, inline = TRUE,
                              c("Ranked-choice count" = "rcv", "Senate vs. governor" = "split")),
      uiOutput("ak_head"), plotlyOutput("ak_plot", height = "100%"))
  ),

  nav_spacer(),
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
  # The R share measure works for any challenger, so it brings the independent races in
  rshare_on <- reactive(identical(input$tabs, "map") && identical(input$map_style, "fill") &&
                          identical(input$measure, "rshare"))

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
    kind <- switch(measure(), shift = "shift", turnout = "change", rshare = "rshare", relshift = "shift")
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
                           ind = ind_view() && measure() != "turnout",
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
    states_plot(s, focus = input$state)
  })

  # --- Then vs. now scatter --------------------------------------------------
  output$scatter_head <- renderUI({
    d <- filtered()
    if (input$scatter_kind == "turnout") {
      fit <- demo_fit_text(d[is.finite(d$turnout), ], "turnout")
      return(plot_head("Did turnout drop-off track the swing?",
                       tagList(paste("Margin shift (up) by change in votes cast against", baseline_label(input$baseline, d), "(across)."),
                               if (!is.null(fit)) tags$br(), fit),
                       legend_strip(make_scale(d$shift, "shift"), "Shift", ind = ind_view())))
    }
    plot_head("2026 against the baseline",
              paste("2026 margin (up) by", baseline_label(input$baseline, d), "margin (across)."),
              legend_strip(make_scale(d$shift, "shift"), "Shift", ind = ind_view()))
  })
  output$scatter <- renderPlotly({
    d <- filtered()
    d <- d[is.finite(d$shift), ]   # drops Arkansas (no 2020 Democrat) and Alaska on the Senate baseline
    validate(need(nrow(d) > 0, "No counties match. Pick a smaller minimum size or the 2024 baseline."))
    if (input$scatter_kind == "turnout") {
      d <- d[is.finite(d$turnout), ]
      return(demo_plot(d, "turnout", "Votes cast against baseline", FALSE, ind = ind_view()))
    }
    then_now_plot(d, make_scale(d$shift, "shift"), ind = ind_view())
  })

  # --- Demographics ------------------------------------------------------------
  output$demo_head <- renderUI({
    d <- filtered()
    plot_head(demo_title(d, input$demo),
              tagList(paste("Margin shift (up) by", DEMO_AXIS[[input$demo]], "(across)."),
                      tags$br(), demo_fit_text(d, input$demo)),
              if (isTRUE(input$homog)) highlight_key() else
                legend_strip(make_scale(d$shift, "shift"), "Shift", ind = ind_view()))
  })
  output$demo_plot <- renderPlotly({
    validate(need(has_demo, paste(
      "Demographics are not built yet. Run data-raw/04_demographics.R on a computer that can reach census.gov,",
      "then data-raw/02_build_panel.R.")))
    d <- filtered()
    d <- d[is.finite(d[[input$demo]]) & is.finite(d$shift), ]
    validate(need(nrow(d) > 2, "Too few counties match. Pick a smaller minimum size."))
    demo_plot(d, input$demo, names(demo_choices)[demo_choices == input$demo], isTRUE(input$homog), ind = ind_view())
  })

  # --- Movers table -------------------------------------------------------------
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
    req(ak_cvr)
    if (input$ak_view == "rcv") ak_sankey(ak_cvr) else ak_split_plot(ak_cvr)
  })

  output$sources <- renderDT(sources_table(build_info, panel), server = FALSE)
}

shinyApp(ui, server)
