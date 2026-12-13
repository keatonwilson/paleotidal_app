time_series_ui <- function(id) {

  ns <- NS(id)
  bslib::card(
    bslib::card_header(
      class = "d-flex align-items-center gap-2",
      "Time series",
      shiny::uiOutput(ns("location"), inline = TRUE),
      # hidden until there is a selection
      shinyjs::hidden(shiny::downloadButton(
        ns("download_data"),
        label = NULL,
        icon = bsicons::bs_icon("download"),
        class = "btn-sm btn-outline-primary ms-auto",
        title = "Download CSV",
        `aria-label` = "Download CSV"
      ))
    ),
    bslib::card_body(
      # tighter than bslib's default gap between legend and graph
      style = "gap: 0.25rem;",
      # only rendered while a graph is showing
      shiny::uiOutput(ns("marker_legend")),
      bslib::as_fill_carrier(
        class = "justify-content-center align-items-center",
        shiny::uiOutput(ns("timeseries_plot"))
      )
    ),
    full_screen = TRUE
  )

}

# centred icon and muted text for when there is no graph to show
empty_state = function(icon, text) {
  shiny::div(class = "empty-state text-center text-body-secondary",
             bsicons::bs_icon(icon, size = "2rem"),
             shiny::p(class = "mt-2 mb-0", text))
}

# marker colour by land type, shared by the graphs and the legend
MARKER_COLOURS = c(water = "#6baed6", land = "#8b5a2b", ice = "#e5e7eb")

# key to the marker shapes on the graphs (matches the symbols in ts_plot);
# drawn in the current text colour so it follows light/dark mode
marker_legend = function(dark = FALSE) {
  # filled markers are outlined in the line colour, as on the graphs
  edge = ts_colours(dark)$line
  svg = function(shape) {
    shiny::HTML(paste0(
      "<svg width='14' height='14' viewBox='0 0 14 14' aria-hidden='true' ",
      "style='vertical-align:-2px' fill='currentColor' stroke='currentColor'>",
      shape, "</svg>"))
  }
  item = function(shape, label) {
    shiny::span(class = "d-inline-flex align-items-center gap-1", svg(shape), label)
  }
  shiny::div(
    class = "d-flex justify-content-center flex-wrap gap-3 small text-body-secondary",
    item(paste0("<circle cx='7' cy='7' r='4.5' fill='", MARKER_COLOURS[["water"]],
                "' stroke='", edge, "' stroke-width='1'/>"), "Water"),
    item(paste0("<polygon points='7,1 13,7 7,13 1,7' fill='",
                MARKER_COLOURS[["land"]], "' stroke='", edge,
                "' stroke-width='1'/>"), "Land"),
    item(paste0("<polygon points='7,1.5 13,12 1,12' fill='",
                MARKER_COLOURS[["ice"]], "' stroke='", edge,
                "' stroke-width='1'/>"), "Ice")
  )
}

# columns in the downloaded csv: the shared ones first, in the same order for
# every data type, then whatever is specific to the type
shared_cols = c("longitude", "latitude", "year", "land_type", "rsl",
                "elevation_amplitude")
extra_cols = list(
  "M\u2082 Elevation Amplitude" = NULL,
  `Tidal Current` = "vel",
  `Seasonal Stratification` = "strat",
  `Peak Bed Stress` = c("BSS_u", "BSS_v", "BSS_magnitude"),
  `Water Depth` = "depth",
  # PALTIDE2 only
  `Peak Bed Stress (90th pct)` = "BSS_magnitude",
  `Spring Tidal Range` = "spring_range",
  `Relative Sea Level` = NULL,
  `Ice Thickness` = "ice_thickness"
)
download_cols = function(datatype) c(shared_cols, extra_cols[[datatype]])

# candidate tick steps (metres) and padding for each graph's y-axis
RSL_PAD = 10
RSL_STEPS = c(5, 10, 20, 25, 50, 100, 200)
AMP_PAD = 0.25
AMP_STEPS = c(0.1, 0.2, 0.25, 0.5, 1, 2)

# y-axis limits for the data range: padded by `pad`, then rounded outward to a
# multiple of the smallest step in `steps` that gives at most 6 intervals, so
# both ends of the axis carry a label. `lower` pins the bottom (e.g. 0).
axis_limits = function(data_range, pad, steps, lower = NULL) {
  padded = data_range + c(-pad, pad)
  if (!is.null(lower)) padded[1] = lower
  step = steps[which(diff(padded) / steps <= 6)[1]]
  if (is.na(step)) step = max(steps)
  bottom = if (is.null(lower)) floor(padded[1] / step) * step else lower
  list(range = c(bottom, ceiling(padded[2] / step) * step), dtick = step)
}

# one variable through time at the clicked cell: markers by land type on a line
ts_plot = function(df, line_colour, label, yaxis) {
  land = as.character(df$land_type)
  marker_colour = unname(MARKER_COLOURS[land])
  plotly::plot_ly(df, x = ~year, y = ~value) |>
    plotly::add_lines(line = list(color = line_colour, width = 2),
                      hoverinfo = "skip") |>
    plotly::add_markers(# alpha = 1: plotly's default makes markers translucent
                        alpha = 1,
                        # symbols are set per point: plotly ignores the
                        # `symbols` argument when a lines trace comes first
                        # land slightly larger
                        marker = list(color = marker_colour,
                                      symbol = unname(c(water = "circle",
                                                        land = "diamond",
                                                        ice = "triangle-up")[land]),
                                      opacity = 1,
                                      size = unname(c(water = 10, land = 10.5, ice = 11.5)[land]),
                                      # every marker gets a line-coloured border
                                      line = list(color = line_colour, width = 1)),
                        text = ~stringr::str_to_title(land_type),
                        hovertemplate = paste0(label, ": %{y} m<br>",
                                               "%{x}K BP · %{text}<extra></extra>")) |>
    # standoff keeps the title clear of the tick labels; it lives here because
    # layout() would replace the title text with a bare standoff list
    plotly::layout(yaxis = modifyList(yaxis, list(title = list(text = yaxis$title, standoff = 8))))
}

# graph colours for the app's light/dark mode
ts_colours = function(dark) {
  if (dark) list(ink = "#cbd5e1", grid = "rgba(255,255,255,0.08)", accent = "#5eead4",
                 line = "#94a3b8")
  else list(ink = "#334155", grid = "rgba(15,23,42,0.08)", accent = "#0b6e7f",
            line = "#4b5563")
}

# dashed line through both graphs at the year on the map, labelled above
year_marker = function(year, dark) {
  colour = ts_colours(dark)$accent
  list(
    shapes = list(list(type = "line", xref = "x", yref = "paper",
                       x0 = year, x1 = year, y0 = 0, y1 = 1,
                       line = list(color = colour, width = 1.5, dash = "dash"))),
    annotations = list(list(text = paste0(year, "K BP"), showarrow = FALSE,
                            xref = "x", yref = "paper", x = year, y = 1,
                            yanchor = "bottom",
                            font = list(color = colour, size = 11)))
  )
}

# shared look for the stacked graphs, following the app's light/dark mode
ts_layout = function(p, dark) {
  ink = ts_colours(dark)$ink
  grid = ts_colours(dark)$grid
  p |>
    plotly::layout(
      paper_bgcolor = "rgba(0,0,0,0)",
      plot_bgcolor = "rgba(0,0,0,0)",
      font = list(family = "Inter, system-ui, sans-serif", size = 12, color = ink),
      xaxis = list(title = "Thousand years BP", range = c(22, -0.5), # -0.5: room for the 0 K BP marker, which plotly clips at the edge
                   gridcolor = grid, zeroline = FALSE,
                   # guide line at the cursor's year
                   showspikes = TRUE, spikemode = "across", spikesnap = "cursor",
                   spikethickness = 1, spikedash = "dot", spikecolor = ink),
      # automargin widens the left margin to fit the longest axis label
      yaxis = list(gridcolor = grid, zerolinecolor = grid, automargin = TRUE),
      yaxis2 = list(gridcolor = grid, zerolinecolor = grid, automargin = TRUE),
      hoverlabel = list(font = list(family = "Inter, system-ui, sans-serif")),
      # room above and to the right for the year marker's label
      margin = list(l = 10, r = 24, t = 24, b = 10),
      showlegend = FALSE
    ) |>
    plotly::config(displayModeBar = FALSE)
}

time_series_server <- function(id,
                               click,
                               data,
                               inputs,
                               dark_mode
                               ) {
  moduleServer(id, function(input, output, session) {

    is_dark = reactive(identical(dark_mode(), "dark"))

# Calculations ------------------------------------------------------------

    # every variable at all 22 time steps for the grid cell closest to the
    # clicked point - feeds both the plot and the download
    cell_data = reactive({
      req(click())

      # the view name comes from the folder names in data/app, not from input
      region = match.arg(data$region, names(statics))
      static = statics[[region]]

      ix = which.min(abs(static$xs - click()$lng))
      iy = which.min(abs(static$ys - click()$lat))

      DBI::dbGetQuery(con,
                      glue::glue("SELECT * FROM cube_{region} WHERE cell = ? ORDER BY year"),
                      params = list((iy - 1L) * length(static$xs) + ix)) |>
        dplyr::mutate(land_type = factor(land_type,
                                         levels = c("water",
                                                    "land",
                                                    "ice")))
    })

# Render Plotly Timeseries ------------------------------------------------

    # location of the cell behind the graphs, as a badge in the card header
    output$location = shiny::renderUI({
      req(!is.null(statics[[data$region]]$xs), click(), nrow(cell_data()) > 0)
      shiny::span(class = "badge rounded-pill bg-body-tertiary text-body border fw-normal",
                  sprintf("%.2f, %.2f", cell_data()$y[1], cell_data()$x[1]))
    })

    output$marker_legend = shiny::renderUI({
      req(!is.null(statics[[data$region]]$xs), click(), nrow(cell_data()) > 0)
      marker_legend(is_dark())
    })

    output$timeseries_plot = shiny::renderUI({

      if (is.null(statics[[data$region]]$xs)) {
        return(empty_state("hourglass", "No time series for this region yet"))
      }
      if (is.null(click())) {
        return(empty_state("geo-alt", "Click the map to see a time series"))
      }

      # the cube only holds cells with model output
      if (nrow(cell_data()) == 0) {
        return(empty_state("water", "No model data at this point"))
      }

      rsl_data = cell_data() |>
        dplyr::mutate(value = rsl)

      amp_data = cell_data() |>
        dplyr::mutate(value = elevation_amplitude)

      # y-axis fits the plotted RSL, padded; falls back to the old fixed range
      # when the cell has no finite RSL values
      rsl_axis = if (any(is.finite(rsl_data$value))) {
        axis_limits(range(rsl_data$value, na.rm = TRUE), RSL_PAD, RSL_STEPS)
      } else {
        list(range = c(-120, 120), dtick = 40)
      }

      # bottom stays at 0; the top fits the amplitude
      amp_axis = if (any(is.finite(amp_data$value))) {
        axis_limits(range(amp_data$value, na.rm = TRUE), AMP_PAD, AMP_STEPS,
                    lower = 0)
      } else {
        list(range = c(0, 6), dtick = 1)
      }

      # drawn at the current year; the observer below moves it after that, so
      # a year step doesn't redraw the graphs
      marker = isolate(year_marker(as.numeric(inputs$yearBP), is_dark()))

      plotly::subplot(
        ts_plot(rsl_data, ts_colours(is_dark())$line, "RSL",
                list(title = "Relative sea level (m)",
                     range = rsl_axis$range,
                     tick0 = 0, dtick = rsl_axis$dtick)),
        ts_plot(amp_data, ts_colours(is_dark())$line, "M\u2082 amp",
                list(title = "M\u2082 elevation amplitude (m)",
                     range = amp_axis$range,
                     tick0 = 0, dtick = amp_axis$dtick,
                     fixedrange = TRUE)),
        nrows = 2, shareX = TRUE, titleY = TRUE, margin = 0.06
      ) |>
        ts_layout(dark = is_dark()) |>
        # one shape, not a list of them: after subplot() plotly drops a list
        plotly::layout(shapes = marker$shapes[[1]], annotations = marker$annotations)
    })

    # move the year marker (www/map_layers.js) as the slider or animation steps
    observe({
      req(inputs$yearBP)
      session$sendCustomMessage("ts-year", c(
        # held until the map shows this year (www/map_layers.js)
        list(id = session$ns("timeseries_plot"), year = as.numeric(inputs$yearBP)),
        year_marker(as.numeric(inputs$yearBP), is_dark())
      ))
    })

# Download ----------------------------------------------------------------

    # show button while there is something to download
    observe(shinyjs::toggle("download_data", condition = !is.null(click())))

    output$download_data = shiny::downloadHandler(
      filename = function() {
        # Use the selected dataset as the suggested file name
        paste0(gsub("\u2082", "2", data$datatype), ".csv")
      },
      content = function(file) {
        to_download = cell_data() |>
          dplyr::rename(longitude = x, latitude = y) |>
          dplyr::mutate(strat = dplyr::case_when(strat == 1 ~ "mixed",
                                                 strat == 2 ~ "frontal",
                                                 strat == 3 ~ "stratified"))

        # Write the dataset to the `file` that will be downloaded
        # the two model runs have different columns
        cols = intersect(download_cols(data$datatype), names(to_download))
        write.csv(to_download[cols], file, row.names = FALSE)
      }
    )

    # returns closest lat lon out of it - this will make it easy to
    # plop on a marker for folks to know where they clicked.
    reactive({
      req(nrow(cell_data()) > 0)
      list(lat = cell_data()$y[1],
           lon = cell_data()$x[1])
    })

  })
}
