map_ui <- function(id) {

  # ns <- NS(id)
  # leaflet::leafletOutput(ns("map"))

}

# Land, and water depth from shallow (light) to deep (dark). Baked into the
# layers too, by data_pre_processing/build_backend.R. The light end of depth
# stays darker than the ice colour so shallow water doesn't look iced.
land_col = "#c8b79a"
ice_col = "#ffffff"
depth_cols = c("#9ecae1", "#08306b")

# What differs between data types: the layer file prefix and the legend.
# The colours themselves are baked into the pre-rendered layers by
# data_pre_processing/build_backend.R, so the domains here must match it.
map_layers = list(
  "M\u2082 Elevation Amplitude" = list(prefix = "amp",
                           title = "M\u2082 Elevation Amplitude (m)",
                           domain = c(0, 5), values = c(0, 4), bins = 5),
  `Tidal Current` = list(prefix = "vel",
                         title = "Tidal Current (m/s)",
                         domain = c(0, 2.5), values = c(0, 1.6), bins = 4),
  `Peak Bed Stress` = list(prefix = "bss",
                           title = "Peak Bed Stress (N/m<sup>2</sup>)",
                           domain = c(0, 15), values = c(0, 15), bins = 4),
  `Peak Bed Stress (90th pct)` = list(prefix = "bss90",
                                      title = "Peak Bed Stress, 90th pct (N/m<sup>2</sup>)",
                                      domain = c(0, 5), values = c(0, 5), bins = 5),
  `Spring Tidal Range` = list(prefix = "range",
                              title = "Spring Tidal Range (m)",
                              domain = c(0, 11), values = c(0, 11), bins = 5),
  `Seasonal Stratification` = list(prefix = "strat"),
  `Water Depth` = list(prefix = "depth",
                       title = "Water Depth (m, capped at 500)",
                       palette = depth_cols,
                       domain = c(0, 500), values = c(0, 500), bins = 5),
  `Relative Sea Level` = list(prefix = "rsl",
                              title = "Relative Sea Level (m)",
                              palette = "RdBu",
                              domain = c(-150, 150), values = c(-150, 150), bins = 6),
  `Ice Thickness` = list(prefix = "icethk",
                         title = "Ice Thickness (m)",
                         palette = "Blues",
                         domain = c(0, 2500), values = c(0, 2500), bins = 5)
)

# Stratification classes 1-3 (mixed, frontal/transitional, stratified), by
# model run. The colours are baked into the layer PNGs, so a change here needs a
# rebuild (build_backend.R) and the legend follows it.
strat_cols = list(PALTIDE1 = c("#43A2CA", "#A8DDB5", "#f1ffed"),
                  PALTIDE2 = c("#43A2CA", "#A8DDB5", "#f1ffed"))
strat_labels = list(PALTIDE1 = c("Mixed", "Frontal", "Stratified"),
                    PALTIDE2 = c("Mixed", "Transitional", "Stratified"))

map_server <- function(id,
                       inputs,
                       data,
                       map_proxy) {
  moduleServer(id, function(input, output, session) {

    # file under www/ plus its mtime, so a rebuilt file is a new URL and a
    # browser can't reuse the old copy (the static server sends no Cache-Control)
    versioned = function(path) {
      sprintf("%s?v=%d", path, as.integer(file.mtime(file.path("www", path))))
    }

    layer_url = function(prefix, year) {
      versioned(sprintf("layers/%s/%s_%02d.png", data$region, prefix, as.integer(year)))
    }

    # a pre-rendered file to show, stacked by z_index
    layer_msg = function(prefix, year, z_index) {
      static = statics[[data$region]]
      list(url = layer_url(prefix, year),
           bounds = static$bounds[[prefix]],
           options = utils::modifyList(static$raster_opts, list(zIndex = z_index)))
    }

    # Layers: region, data type or year changed
    observe({
      req(data$datatype)

      # holds everything below until the map exists
      map_proxy()
      region = data$region
      years = statics[[region]]$years
      prefix = map_layers[[data$datatype]]$prefix

      # after a region or data type change the other inputs take a moment to
      # catch up; wait for a combination that has a layer
      req(inputs$yearBP %in% years[[prefix]])

      # bed stress arrows are drawn by www/map_layers.js from a file per year.
      # The build's time is in the URLs so a browser never pairs a cached
      # arrow_axes.json with rebuilt arrows, which would draw the wrong rows.
      arrow_version = as.integer(file.mtime(sprintf("www/layers/%s/arrow_axes.json", region)))
      arrow_url = function(year) {
        sprintf("layers/%s/arrows_%02d.bin?v=%d", region, as.integer(year), arrow_version)
      }

      # www/map_layers.js swaps these in together over the previous images, so
      # there is no blank frame and land, ice and arrows change at the same
      # moment. The ice thickness layer is its own ice cover, and RSL shows
      # no ice overlay.
      show_ice = inputs$yearBP %in% years$ice && !prefix %in% c("icethk", "rsl")
      session$sendCustomMessage("swap-layers", list(
        # the graphs' year marker moves when this year shows
        year = as.numeric(inputs$yearBP),
        layers = c(
          list(layer_msg(prefix, inputs$yearBP, 1)),
          if (show_ice) list(layer_msg("ice", inputs$yearBP, 2))
        ),
        # no arrows clears them
        arrows = if (prefix %in% c("bss", "bss90") && inputs$yearBP %in% years$arrows) {
          list(url = arrow_url(inputs$yearBP),
               axes = sprintf("layers/%s/arrow_axes.json?v=%d", region, arrow_version),
               # a list, so that one year is still sent as an array
               preload = as.list(arrow_url(years$arrows)))
        }
      ))
    })

    # Legends: region or data type changed
    observe({
      req(data$datatype)

      layer = map_layers[[data$datatype]]
      years = statics[[data$region]]$years
      req(years[[layer$prefix]])

      mp = map_proxy() |>
        leaflet::clearControls()

      # not shown for RSL, which has no separate land/ice/no-output classes
      if (layer$prefix != "rsl") {
        # cells without output are transparent, so no output shows the hatched
        # map background (--map-hatch, style.css)
        mp = leaflet::addLegend(mp, "topright",
                                colors = c(land_col, ice_col, "var(--map-hatch)"),
                                labels = c("Land", "Ice", "No model output"),
                                opacity = 1)
      }

      if (layer$prefix == "strat") {
        model = statics[[data$region]]$model
        leaflet::addLegend(mp, "bottomright",
                           colors = strat_cols[[model]],
                           labels = strat_labels[[model]],
                           title = "Seasonal Stratification",
                           opacity = 1)
      } else {
        addLegend_decreasing(mp, "bottomright",
                             pal = leaflet::colorNumeric(palette = layer$palette %||% "viridis",
                                                         domain = layer$domain,
                                                         na.color = land_col),
                             values = layer$values, bins = layer$bins,
                             title = layer$title,
                             opacity = 1,
                             decreasing = TRUE)
      }

      # have the browser fetch every year for this data type now, so the
      # slider and play button never wait on the network
      session$sendCustomMessage("preload", as.list(c(layer_url(layer$prefix, years[[layer$prefix]]),
                                                     layer_url("ice", years$ice))))
    })

    # Modern coastline toggle
    observe({
      if (isTRUE(inputs$coast_current)) {
        leaflet::showGroup(map_proxy(), "coast")
      } else {
        leaflet::hideGroup(map_proxy(), "coast")
      }
    })

  })
}
