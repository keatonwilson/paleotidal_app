# CLAUDE.md

## What this is

A Shiny app for exploring paleotidal model outputs (tidal amplitude, stratification,
bed shear stress, tidal current, water depth, RSL, ice) over the last 21k years, from two
model runs: PALTIDE1 (NW Europe) and PALTIDE2 (NW Europe and the Patagonian Shelf; no
tidal current). Map images and a per-cell table are pre-built; the
app only reads them.

## Layout

- `global.R` — reads `statics`, one `static.rds` per folder in `data/app/` (label,
  model, view, layer bounds, `years` available per layer, coastline, grid axes if the
  region has a cube), and opens `con`, a DuckDB connection with a `cube_<region>` view
  per cube. Sourced automatically by Shiny before `ui.R`/`server.R`. A "region" is one
  folder, i.e. one shelf and model run (`nw_europe` = PALTIDE1, `nw_europe_p2`,
  `patagonia` = PALTIDE2). The region in use is per session: `data$region` from
  `mod_data_select.R`, which resolves the chosen shelf `label` and `model` to a folder.
- `ui.R` / `server.R` — two-file Shiny app (no `app.R`). `server.R` is a bare
  `function(input, output, session)`.
- `R/` — auto-sourced by Shiny. `mod_*.R` are Shiny modules (`*_ui` / `*_server`
  pair using `moduleServer`); `fct_*.R` are plain helpers.
- `data/app/<region>/` — `static.rds` and, for regions with per-cell data,
  `cube.parquet` (one row per grid cell and year, one column per variable, sorted by
  `cell`); PALTIDE2 regions also have `outline.rds`, the client's smoothed shelf
  edge drawn over the layers (built by `data_pre_processing/build_outline.R`).
  `data/raw_shape/` — shapefiles. `data/raw/` — model transfers as delivered
  (x/y/value ascii; PALTIDE2 is `data/raw/Transfer2/{NWESS,Patagonia}`); gitignored.
- `www/layers/<region>/` — one pre-rendered PNG per variable and year
  (`amp_00.png` … `ice_21.png`) and the bed stress arrows per year
  (`arrows_00.bin` …, plus `arrow_axes.json`; years in `years$arrows`), served as
  static files. PALTIDE2 arrows come from `ascii_bssvectors/` (lon/lat/u/v), whose
  signs are opposite to PALTIDE1's; the build negates them into PALTIDE1's convention.
- `data_pre_processing/` — not run by the app. In `build_backend.R`, `build_region()`
  builds `data/app/` and `www/layers/` from the long tables and raster bricks that
  `data_pre_process.R` writes; those inputs are no longer in the repo (git history
  only). `build_paltide2()` builds a PALTIDE2 region from its ascii transfer.
- `notes/` — scratch experiments. Not loaded by the app. Ignore unless asked.
- `www/` — static assets (`style.css`, `map_layers.js`, logos).
- `deploy/hf/` + `.github/workflows/deploy-hf.yml` — publish a public preview to a
  Hugging Face Space on every push to `main`. IT can ignore both.

## Conventions

- Namespace-qualify package calls (`bslib::card()`, `leaflet::leaflet()`) rather than
  `library()`. `shiny` itself is the exception — its functions are used bare.
- Native pipe `|>`, and `=` for assignment in app code (`<-` appears in older helpers;
  match the file you're in).
- New UI piece → new `R/mod_<name>.R` with a `<name>_ui(id)` / `<name>_server(id, ...)`
  pair, wired up in `ui.R` and `server.R`. Modules pass reactives to each other as
  arguments, not via the global env.
- The map is one `leaflet` output owned by `server.R`; `mod_map.R` updates it through
  the `map_proxy` reactive it's handed. Don't create a second map output.
- Map layers are swapped by URL, not rendered in R. The swap happens in
  `www/map_layers.js`, which keeps the old image up until the new one has loaded.
  The same file draws the bed stress arrows on a canvas, thinning them by zoom.
  Layer colours are baked into the PNGs, so a palette change means editing
  `build_backend.R` and rebuilding, and keeping the legend domains in `map_layers`
  (`R/mod_map.R`) in step.
- Per-cell data comes from one query, `SELECT * FROM cube_<region> WHERE cell = ?`.
  Don't read the parquet file into memory. A region without a cube has no `xs`/`ys` in
  its static and no time series.
- Not every layer has every year. Use `statics[[region]]$years[[prefix]]`, never a
  hard-coded `0:21`. Layers within a region can sit on different grids; each has its
  own entry in `bounds`.

## R and packages

R 4.6.2, dependencies pinned with renv.

- After cloning or pulling a new `renv.lock`: `renv::restore()`.
- After adding a package: `renv::snapshot()` and commit `renv.lock`.
- Check state with `renv::status()`; it should say the project is consistent.
- `renv/library/` is not committed. `renv.lock`, `renv/activate.R`, and
  `renv/settings.json` are.

## Checks

There is no test suite. Before committing, confirm the app still loads:

```sh
Rscript -e 'library(shiny); source("global.R"); invisible(lapply(list.files("R", full.names=TRUE), source)); source("ui.R"); stopifnot(is.function(source("server.R")$value))'
```

It takes a few seconds. Two bslib "Navigation containers expect..." warnings and a
DuckDB note about `~/.duckdb` are expected.

## Gotchas

- `.Renviron` holds AWS credentials and is gitignored. Never commit it or echo its
  contents.
- The map widget renders behind the About modal at startup, so `map_proxy` waits for
  `input$map_zoom` before it resolves. Proxy calls made earlier would be silently
  dropped.
