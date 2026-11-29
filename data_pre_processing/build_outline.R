# Smoothed shelf outline for the PALTIDE2 regions (issue #123)
#
# The client traced the edge of the model domain and smoothed it, to hide the
# jagged edge of the raster layers. One outline per shelf, used for every layer
# and year. Writes data/app/<region>/outline.rds: a data frame of lng/lat, with
# NA rows between the parts, which leaflet::addPolylines() takes as is.
#
# Separate from build_backend.R so that adding an outline doesn't rebuild the
# layers. Run from the project root: Rscript data_pre_processing/build_outline.R

build_outline = function(region, file) {
  # lon lat per line; "NaN NaN" rows separate the parts
  pts = utils::read.table(file, col.names = c("lng", "lat"))
  pts[is.na(pts$lng) | is.na(pts$lat), ] = NA
  stopifnot(nrow(pts) > 0, all(is.na(pts$lat) | abs(pts$lat) <= 90))
  saveRDS(pts, file.path("data/app", region, "outline.rds"))
}

build_outline("nw_europe_p2", "data/raw/Transfer2/NWESS/Paltides2_shelf_smoothedoutline.txt")
build_outline("patagonia", "data/raw/Transfer2/Patagonia/Paltides2_shelf_smoothedoutline.txt")
