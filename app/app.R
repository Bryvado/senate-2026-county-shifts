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
demo_choices <- c("Urban-rural class (USDA)" = "rucc",
                  "Hispanic share of eligible voters" = "hisp_cvap",
                  "Black share of eligible voters" = "black_cvap",
                  "White share of eligible voters" = "white_cvap",
                  "College degree share" = "college",
                  "Median household income" = "income")
DEMO_AXIS <- c(rucc = "urban-rural class, 1 = big metro to 9 = most rural", hisp_cvap = "Hispanic share of eligible voters", black_cvap = "Black share of eligible voters",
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

APP_TITLE <- "County shifts in the 2026 Senate races"
APP_DESC <- "How every county moved in the 2026 U.S. Senate races, compared with the last race for each seat and with the 2024 presidential vote."
# useBusyIndicators() is a shiny export (shiny >= 1.8.1); skip it on older shiny
busy <- if ("useBusyIndicators" %in% getNamespaceExports("shiny")) shiny::useBusyIndicators() else NULL

ui <- page_sidebar(
  title = tags$h1(class = "app-title", APP_TITLE),
  window_title = APP_TITLE,
  lang = "en",
  theme = theme,
  fillable = TRUE,
  tags$head(
    tags$meta(name = "description", content = APP_DESC),
    tags$meta(property = "og:title", content = APP_TITLE),
    tags$meta(property = "og:description", content = APP_DESC),
    tags$meta(property = "og:type", content = "website"),
    tags$link(rel = "stylesheet", href = FONT_LINK),
    tags$link(rel = "stylesheet", href = "app.css"),
    tags$script(src = "restyle.js")
  ),
  busy,
  sidebar = sidebar(
    width = 290, bg = RWB$paper,
    selectInput("state", "State", state_choices, selected = "ALL"),
    radioButtons("baseline", "Compare with",
                 c("Last race for this seat" = "sen", "2024 president" = "pres")),
    radioButtons("measure", "Measure",
                 c("Margin shift" = "shift", "Shift against the state" = "relshift",
                   "Republican share change" = "rshare", "Turnout change" = "turnout", "2026 margin" = "m26")),
    selectInput("min_votes", "Counties with at least",
                c("Any number of votes" = 0, "1,000 votes" = 1000, "5,000 votes" = 5000,
                  "25,000 votes" = 25000, "100,000 votes" = 1e5)),
    checkboxInput("firm_only", "Certified and official results only", FALSE),
    selectInput("seats", "Seats", c("All seats" = "all", "Open seats" = "open",
                                     "Incumbent ran (incl. appointed)" = "inc")),
    conditionalPanel(
      "input.state === 'ALL'",
      checkboxInput("include_ind", "Include the independent races (ID MT NE SD)", FALSE)
    ),
    conditionalPanel(
      "input.tabs === 'Map'",
      radioButtons("map_style", "Map style",
                   c("Shaded counties" = "fill", "Shift arrows" = "arrows")),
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
      "States",
      uiOutput("states_head"),
      plotlyOutput("states_plot", height = "100%")
    ),
    nav_panel(
      "Then vs. now",
      div(class = "movers-dir",
          radioButtons("scatter_kind", NULL, inline = TRUE,
                       c("2026 against the baseline" = "then", "Shift against turnout change" = "turnout"))),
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
      div(class = "movers-dir",
          radioButtons("movers_dir", NULL, inline = TRUE,
                       c("Toward the challenger" = "pos", "Toward Republicans" = "neg"))),
      DTOutput("movers")
    ),
    if (!is.null(ak_cvr)) nav_panel(
      "Alaska ballots",
      div(class = "movers-dir",
          radioButtons("ak_view", NULL, inline = TRUE,
                       c("Ranked-choice count" = "rcv", "Senate vs. governor by district" = "split"))),
      uiOutput("ak_head"),
      plotlyOutput("ak_plot", height = "100%")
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
    else if (!isTRUE(input$include_ind) && input$measure != "rshare") d <- d[!d$state %in% IND_STATES, ]
    d <- d[d$tot26 >= as.numeric(input$min_votes), ]
    if (isTRUE(input$firm_only)) d <- d[d$tier != "backup", ]
    if (input$seats == "open") d <- d[d$seat_status == "open", ]
    if (input$seats == "inc") d <- d[d$seat_status != "open", ]
    d
  }) |> bindCache(input$state, input$baseline, input$min_votes, input$firm_only, input$include_ind,
                  input$measure == "rshare", input$seats)

  ind_view <- reactive(is_ind(input$state))

  measure_values <- reactive({
    d <- filtered()
    switch(input$measure, shift = d$shift, turnout = d$turnout, m26 = d$m26,
           rshare = d$rshare, relshift = d$relshift)
  })

  scale <- reactive({
    kind <- switch(input$measure, shift = "shift", turnout = "change", m26 = "margin",
                   rshare = "rshare", relshift = "shift")
    v <- measure_values()
    make_scale(v, kind)
  })

  # --- Headline card -------------------------------------------------------------
  output$headline <- renderUI({
    if (input$measure == "rshare") return(rshare_headline(filtered(), input$state, input$baseline, build_info))
    headline_card(filtered(), input$state, input$baseline, as.numeric(input$min_votes), input$firm_only,
                  isTRUE(input$include_ind), build_info)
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
      addEasyButtonBar(
        easyButton(icon = "<b>US</b>", title = "Show the lower 48",
                   onClick = JS("function(btn, map) { map.fitBounds([[24.5, -124.8], [49.4, -66.9]]); }")),
        easyButton(icon = "<b>AK</b>", title = "Show Alaska",
                   onClick = JS("function(btn, map) { map.fitBounds([[52, -170], [71.5, -130]]); }"))) |>
      htmlwidgets::onRender("function(el, x) { window.rwbMapReady(this); }")
  })

  observe({
    d <- filtered(); sc <- scale(); v <- measure_values()
    msg <- map_style(counties, panel, d, v, sc, input$state, input$baseline, input$measure,
                     arrows = if (identical(input$map_style, "arrows")) county_pts)
    session$sendCustomMessage("rwb-restyle", msg)
  })

  observeEvent(input$basemap, {
    leafletProxy("map") |> set_basemap(input$basemap)
  }, ignoreInit = TRUE)

  # Nebraska gets a third baseline: Osborn's own 2024 race
  BASE_CHOICES <- c("Last race for this seat" = "sen", "2024 president" = "pres")
  observeEvent(input$state, {
    if (input$state == "NE")
      updateRadioButtons(session, "baseline", selected = input$baseline,
                         choices = c(BASE_CHOICES, "Osborn's 2024 race (same independent)" = "osborn"))
    else
      updateRadioButtons(session, "baseline", choices = BASE_CHOICES,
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

  observeEvent(input$state, {
    b <- if (input$state == "ALL") c(-124.8, 24.5, -66.9, 49.4) else state_bbox[[input$state]]
    if (input$state == "AK") b <- c(-170, 52, -130, 71.5)
    leafletProxy("map") |> fitBounds(b[1], b[2], b[3], b[4])
  }, ignoreInit = TRUE)

  pending_any <- reactive({
    st <- if (input$state == "ALL") unique(filtered()$state) else input$state
    any(build_info$units[build_info$state %in% st] < build_info$expected_units[build_info$state %in% st])
  })
  output$map_head <- renderUI({
    if (identical(input$map_style, "arrows")) {
      d <- filtered()
      return(plot_head(paste(if (input$state == "ALL") "Shift arrows by county" else paste(STATE_NAMES[[input$state]], "shift arrows")),
                       paste(measure_subtitle("shift", input$baseline, d), "\u00b7 arrows always show the margin shift"),
                       arrow_key(sc_arrow_max(d$shift), ind = ind_view())))
    }
    plot_head(measure_title(input$measure, input$state),
              measure_subtitle(input$measure, input$baseline, filtered()),
              legend_strip(scale(), legend_title(input$measure),
                           ind = ind_view() && input$measure != "turnout",
                           pending = pending_any(),
                           has_data = any(is.finite(measure_values()))))
  })
  output$map_caption <- renderUI({
    div(class = "plot-caption", map_caption(input$state, input$baseline))
  })

  # --- Then vs. now scatter --------------------------------------------------
  output$states_head <- renderUI({
    d <- filtered(); s <- state_summary(d)
    sub <- paste("Statewide margin,", baseline_label(input$baseline, d), "(hollow) to 2026 (solid), sorted by swing.")
    if (!is.null(s)) sub <- paste(sub, sprintf("%d of %d states swung toward the challenger.", sum(s$swing > 0), nrow(s)))
    plot_head("How each state swung", sub, states_key())
  })
  # --- Alaska ballots (cast vote records) ------------------------------------
  output$ak_head <- renderUI({
    req(ak_cvr)
    if (input$ak_view == "rcv")
      plot_head("How Alaska's ranked-choice count played out",
                tagList(ak_rcv_text(ak_cvr), tags$br(),
                        span(class = "tt-soft", paste("Where the other candidates' ballots ended up.", ak_transfer_text(ak_cvr)))),
                div(class = "rwb-legend", span(class = "tt-soft",
                    "Left: each ballot's first choice. Right: where it counted in the final round. Built from the state's cast vote records, one per ballot.")))
    else
      plot_head("Who split their ticket between Senate and governor",
                tagList("Share of ballots that backed one party for Senate and the other for governor (first choices, up), by the Senate's final-round margin (across). Dot size is ballots cast.",
                        tags$br(), span(class = "tt-soft", ak_split_text(ak_cvr))),
                legend_strip(make_scale(ak_split_data(ak_cvr)$margin, "margin"), "Final-round margin"))
  })
  output$ak_plot <- renderPlotly({
    req(ak_cvr)
    if (input$ak_view == "rcv") ak_sankey(ak_cvr) else ak_split_plot(ak_cvr)
  })

  output$states_plot <- renderPlotly({
    s <- state_summary(filtered())
    validate(need(!is.null(s), "No states match the filters."))
    states_plot(s)
  })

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
              paste("2026 margin (up) by", baseline_label(input$baseline, d), "margin (across).",
                    "Dots above the dotted line moved toward the challenger."),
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
    fit <- demo_fit_text(filtered(), input$demo)
    plot_head("Shift by county makeup",
              tagList(paste("Margin shift (up) by", DEMO_AXIS[[input$demo]], "(across)."),
                      if (!is.null(fit)) tags$br(), fit),
              if (isTRUE(input$homog)) highlight_key() else
                legend_strip(make_scale(filtered()$shift, "shift"), "Shift", ind = ind_view()))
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
  output$movers_head <- renderUI({
    plot_head("Biggest movers",
              paste("Sorted by margin shift since", baseline_label(input$baseline, filtered())), NULL)
  })
  output$movers <- renderDT(movers_table(filtered(), input$movers_dir), server = FALSE)

  output$sources <- renderDT(sources_table(build_info, panel), server = FALSE)
}

shinyApp(ui, server)
