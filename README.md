# PALTIDE+: Paleotidal Visualization Shiny Application

[![DOI](https://zenodo.org/badge/649434353.svg)](https://zenodo.org/doi/10.5281/zenodo.10020155)


A tool built in shiny to explore ocean-based models going back 21k
years.

## Description

PALTIDE+ lets nonmodelers explore paleotidal model outputs on a map, at
1,000 year steps from 21 thousand years before present to today. It holds
two model runs, picked with the Region and Model buttons:

| Region | Model | Data types |
|---|---|---|
| Northwest European Shelf | PALTIDE1 | M₂ elevation amplitude, seasonal stratification, peak bed stress, tidal current |
| Northwest European Shelf | PALTIDE2 | M₂ elevation amplitude, spring tidal range, seasonal stratification, peak bed stress (90th percentile), water depth, relative sea level, ice thickness |
| Patagonian Shelf | PALTIDE2 | Same as above |

Move the time slider or press play to step through time. Click a cell to
see relative sea level and M₂ elevation amplitude through time, and
download that cell's values as a CSV. The modern coastline can be toggled
on, and cells without model output are hatched.

## Test deployment

A preview of `main` runs at <https://keatonwilson-paltide-v2.hf.space>
(Hugging Face Space: <https://huggingface.co/spaces/keatonwilson/paltide_v2>).
It redeploys on every push to `main`, and the first visit after it has
been idle takes about a minute to wake up.

## Bed stress arrow notes

- **Patagonia vector gaps** (#113, PR #118, merged). The vector files leave out 1.5% (0 ka)
  to 6% (21 ka) of the shelf cells that have bss90 values. About 80% of those cells
  have bss90 above 0.1 N/m², and some reach 20-25 N/m². Question for Sophie:
  are these left out on purpose?
- **#118 (#113), PALTIDE2 bed stress arrows.** The vector signs were kept. PALTIDE2's
  u, v point opposite to PALTIDE1's on shared cells (median 180°), so the build
  negates them. `build_paltide2()` stops if `ascii_bssvectors/` is missing.

## Getting Started

```         
git clone https://github.com/keatonwilson/paleotidal_app.git
```

### Dependencies

-   Package dependencies (and R) are handled via
    [renv](https://rstudio.github.io/renv/index.html). Run
    `renv::restore()` to get started after cloning.
    
Then run the app from the project root:

```r
shiny::runApp()
```

### File structure

- `global.R`, `ui.R`, `server.R`: the Shiny app
- `R/`: Shiny modules (`mod_*.R`) and helpers (`fct_*.R`)
- `www/`: stylesheet, JavaScript and logos
  - `layers/<region>/` contains one pre-rendered map image per variable and time step, and the bed stress arrows for each time step (`arrows_*.bin`)
    - Arrows are written for cells with any stress, with no minimum. PALTIDE1 uses every 2nd grid cell in each direction. PALTIDE2 uses every 4th column and every row (`row_stride` in `arrow_axes.json`), so the browser can choose rows that match the columns at any latitude; its arrows only go on cells that have a bss90 value.
    - `www/map_layers.js` thins them further by zoom, to about 12 px apart on screen in both directions and evenly spaced within the view. Weak stress draws as a short arrow or dot.
- `data/app/<region>/`: with `www/layers/`, everything the app reads at runtime. The regions are `nw_europe` (PALTIDE1), `nw_europe_p2` and `patagonia` (PALTIDE2).
  - `cube.parquet` holds one row per grid cell and time step with a column per model variable. It is queried with DuckDB when the map is clicked.
  - `static.rds` holds the region's labels, map view, grid axes, layer bounds and years, and coastline
- `data/raw_shape/`: source shapefiles
- `data_pre_processing/`: builds the runtime data. Not used by the running app.
- `deploy/` and `.github/workflows/deploy-hf.yml`: the preview deployment only

### Rebuilding the data

The app's data is committed, so this is only needed when a new model
transfer arrives. The PALTIDE2 transfers are not in git (Keaton has them).
Put them in `data/raw/Transfer2/{NWESS,Patagonia}`, then run:

```sh
Rscript data_pre_processing/build_backend.R              # both PALTIDE2 regions
Rscript data_pre_processing/build_backend.R patagonia    # or just one
```

The build replaces the region's `data/app/` and `www/layers/` folders, and
stops before deleting anything if an input folder is missing. PALTIDE1
(`nw_europe`) can't be rebuilt this way, because its inputs are only in git
history.

Layer file names don't change between builds, so a browser may keep showing
the old images. Clear its cache before checking a rebuild
([#141](https://github.com/keatonwilson/paleotidal_app/issues/141)).

### Help & Authors

For help, contact [Keaton Wilson](mailto:keatonwilson@me.com) or [Jessica
Guo](mailto:jessicaguo@arizona.edu).

The app was designed by James Scourse and Sophie Ward, and developed by
Keaton Wilson, Jessica Guo and Michael Colabello. Publications to cite are
listed in the app's About window.

### Version History

See the [commit
history](https://github.com/keatonwilson/paleotidal_app/commits/main) or
[releases](https://github.com/keatonwilson/paleotidal_app/releases).

### License

This project is currently licensed privately, and is not available for
distribution.

### Acknowledgments

Inspiration, code snippets, etc. \*
[awesome-readme](https://github.com/matiassingers/awesome-readme)
