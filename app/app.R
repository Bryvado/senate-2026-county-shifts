# County shifts in the 2026 Senate races
# GWU Data Visualization final project (Shiny app track)
#
# The app only filters and draws. Every join and calculation happens ahead of
# time in data-raw/ (see the repo README), which writes data/panel.rds,
# data/counties.rds, data/states.rds and data/build_info.csv.

suppressPackageStartupMessages({
  library(shiny); library(bslib); library(leaflet); library(plotly)
  library(DT); library(dplyr); library(sf)
})
source("R/theme_rwb.R", local = TRUE)
source("R/helpers.R", local = TRUE)

# --- Data: read once per process, shared by every viewer ---------------------
panel <- readRDS("data/panel.rds")
counties <- readRDS("data/counties.rds")
states_outline <- readRDS("data/states.rds")
build_info <- read.csv("data/build_info.csv", stringsAsFactors = FALSE)

race_states <- sort(unique(panel$state))
counties <- counties[counties$state %in% race_states, ]
state_bbox <- lapply(split(counties, counties$state), function(s) as.numeric(st_bbox(s)))
has_demo <- !all(is.na(panel$hisp_cvap))

state_choices <- c("All states" = "ALL", setNames(race_states, STATE_NAMES[race_states]))
demo_choices <- c("Hispanic share of eligible voters" = "hisp_cvap",
                  "Black share of eligible voters" = "black_cvap",
                  "White share of eligible voters" = "white_cvap",
                  "College degree share" = "college",
                  "Median household income" = "income")
DEMO_AXIS <- c(hisp_cvap = "Hispanic share of eligible voters", black_cvap = "Black share of eligible voters",
               white_cvap = "White share of eligible voters", college = "college degree share",
               income = "median household income")
demo_choices <- demo_choices[vapply(demo_choices, function(v) any(!is.na(panel[[v]])), logical(1)) | !has_demo]

# --- UI ------------------------------------------------------------------------
theme <- bs_theme(
  version = 5, bg = RWB$paper, fg = RWB$ink, primary = RWB$accent[1],
  secondary = RWB$soft, border_color = RWB$rule,
  base_font = font_collection("IBM Plex Sans Condensed", "Arial Narrow", "sans-serif"),
  heading_font = font_collection("Source Serif 4", "Georgia", "serif"),
  font_scale = 0.95, "border-radius" = "2px", "card-border-radius" = "2px"
)

ui <- page_sidebar(
  title = div(class = "app-title", "County shifts in the 2026 Senate races"),
  theme = theme,
  fillable = TRUE,
  tags$head(
    tags$link(rel = "stylesheet", href = FONT_LINK),
    tags$link(rel = "stylesheet", href = "app.css"),
    tags$script(src = "restyle.js")
  ),
  sidebar = sidebar(
    width = 290, bg = RWB$paper,
    selectInput("state", "State", state_choices, selected = "ALL"),
    radioButtons("baseline", "Compare with",
                 c("Last race for this seat" = "sen", "2024 president" = "pres")),
    radioButtons("measure", "Measure",
                 c("Margin shift" = "shift", "Turnout change" = "turnout", "2026 margin" = "m26")),
    sliderInput("min_votes", "Minimum votes cast in 2026", min = 0, max = 50000,
                value = 0, step = 1000, ticks = FALSE, sep = ","),
    checkboxInput("firm_only", "Certified and official results only", FALSE),
    conditionalPanel(
      "input.tabs === 'Map'",
      selectInput("basemap", "Basemap", basemap_choices, selected = "light_nolabels")
    ),
    conditionalPanel(
      "input.tabs === 'Demographics'",
      selectInput("demo", "Demographic", demo_choices),
      checkboxInput("homog", "Highlight counties where one group is 85% or more", FALSE)
    ),
    accordion(
      open = FALSE,
      accordion_panel(
        "About",
        p("Each county's margin is the main challenger minus the Republican, in points of all votes cast.",
          "The shift is the 2026 margin minus the baseline margin. Positive numbers moved toward the challenger."),
        p("2026 results are a mix of certified, official uncertified and backup sources while states finish certifying.",
          "The Sources tab lists each state."),
        p("County data show how places moved, not how groups of voters moved.")
      )
    )
  ),
  uiOutput("headline"),
  navset_card_tab(
    id = "tabs", full_screen = TRUE,
    nav_panel(
      "Map",
      uiOutput("map_head"),
      leafletOutput("map", height = "100%"),
      uiOutput("map_caption")
    ),
    nav_panel(
      "Then vs. now",
      uiOutput("scatter_head"),
      plotlyOutput("scatter", height = "100%")
    ),
    nav_panel(
      "Demographics",
      uiOutput("demo_head"),
      plotlyOutput("demo_plot", height = "100%")
    ),
    nav_panel(
      "Biggest movers",
      uiOutput("movers_head"),
      DTOutput("movers")
    ),
    nav_panel(
      "Sources",
      div(class = "plot-head",
          h3(class = "plot-title", "Where each state's numbers come from"),
          div(class = "plot-sub", paste("Data built", build_info$built[1]))),
      DTOutput("sources")
    )
  )
)

# --- Server ----------------------------------------------------------------------
server <- function(input, output, session) {

  # The one reactive every output uses
  filtered <- reactive({
    d <- with_baseline(panel, input$baseline)
    if (input$state != "ALL") d <- d[d$state == input$state, ]
    d <- d[d$tot26 >= input$min_votes, ]
    if (isTRUE(input$firm_only)) d <- d[d$tier != "backup", ]
    d
  }) |> bindCache(input$state, input$baseline, input$min_votes, input$firm_only)

  measure_values <- reactive({
    d <- filtered()
    switch(input$measure, shift = d$shift, turnout = d$turnout, m26 = d$m26)
  })

  scale <- reactive({
    kind <- switch(input$measure, shift = "shift", turnout = "metric", m26 = "margin")
    v <- measure_values()
    make_scale(v, kind)
  })

  # --- Headline card -------------------------------------------------------------
  output$headline <- renderUI({
    headline_card(filtered(), input$state, input$baseline, input$min_votes, input$firm_only)
  })

  # --- Map ---------------------------------------------------------------------
  output$map <- renderLeaflet({
    leaflet(counties, options = leafletOptions(zoomSnap = 0.25, zoomDelta = 0.5,
                                               minZoom = 3, attributionControl = TRUE)) |>
      addMapPane("cartoLabels", zIndex = 450) |>   # labels sit above the county fills
      set_basemap(isolate(input$basemap)) |>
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
    msg <- map_style(counties, panel, d, v, sc, input$state, input$baseline, input$measure)
    session$sendCustomMessage("rwb-restyle", msg)
  })

  observeEvent(input$basemap, {
    leafletProxy("map") |> set_basemap(input$basemap)
  }, ignoreInit = TRUE)

  observeEvent(input$state, {
    b <- if (input$state == "ALL") c(-124.8, 24.5, -66.9, 49.4) else state_bbox[[input$state]]
    if (input$state == "AK") b <- c(-170, 52, -130, 71.5)
    leafletProxy("map") |> fitBounds(b[1], b[2], b[3], b[4])
  }, ignoreInit = TRUE)

  output$map_head <- renderUI({
    plot_head(measure_title(input$measure, input$state),
              measure_subtitle(input$measure, input$baseline, filtered()),
              legend_strip(scale(), legend_title(input$measure)))
  })
  output$map_caption <- renderUI({
    div(class = "plot-caption", map_caption(input$state, input$baseline))
  })

  # --- Then vs. now scatter --------------------------------------------------
  output$scatter_head <- renderUI({
    d <- filtered()
    plot_head("2026 against the baseline",
              paste("2026 margin (up) by", baseline_label(input$baseline, d), "margin (across)"),
              legend_strip(make_scale(d$shift, "shift"), "Shift"))
  })
  output$scatter <- renderPlotly({
    d <- filtered()
    d <- d[is.finite(d$m_base) & is.finite(d$m26), ]
    validate(need(nrow(d) > 0, "No counties match. Lower the minimum size or pick the 2024 baseline."))
    then_now_plot(d, make_scale(d$shift, "shift"))
  })

  # --- Demographics ------------------------------------------------------------
  output$demo_head <- renderUI({
    plot_head("Shift by county makeup",
              paste("Margin shift (up) by", DEMO_AXIS[[input$demo]], "(across)"),
              if (isTRUE(input$homog)) highlight_key() else
                legend_strip(make_scale(filtered()$shift, "shift"), "Shift"))
  })
  output$demo_plot <- renderPlotly({
    validate(need(has_demo, paste(
      "Demographics are not built yet. Run data-raw/04_demographics.R on a computer that can reach census.gov,",
      "then data-raw/02_build_panel.R.")))
    d <- filtered()
    d <- d[is.finite(d[[input$demo]]) & is.finite(d$shift), ]
    validate(need(nrow(d) > 2, "Too few counties match. Lower the minimum size."))
    demo_plot(d, input$demo, names(demo_choices)[demo_choices == input$demo], isTRUE(input$homog))
  })

  # --- Movers table -------------------------------------------------------------
  output$movers_head <- renderUI({
    plot_head("Biggest movers",
              paste("Sorted by margin shift since", baseline_label(input$baseline, filtered())), NULL)
  })
  output$movers <- renderDT(movers_table(filtered()), server = FALSE)

  output$sources <- renderDT(sources_table(build_info, panel), server = FALSE)
}

shinyApp(ui, server)
