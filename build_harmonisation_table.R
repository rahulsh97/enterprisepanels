# Regenerate inst/extdata/wbes_harmonisation.csv from this canonical source.
# Run from the package root: source("data-raw/build_harmonisation_table.R")
#
# The CSV in inst/extdata is the authoritative copy committed to the repo.
# Edit this script to add new wave mappings, then re-run and commit both files.

library(readr)

crosswalk <- read_csv("inst/extdata/wbes_harmonisation.csv", show_col_types = FALSE)

# Sanity checks
stopifnot(all(c("wave", "raw_name", "canonical", "label", "unit") %in% names(crosswalk)))
stopifnot(!anyNA(crosswalk$wave))
stopifnot(!anyNA(crosswalk$raw_name))
stopifnot(!anyNA(crosswalk$canonical))

dupes <- crosswalk[duplicated(paste(crosswalk$wave, crosswalk$raw_name)), ]
if (nrow(dupes) > 0) {
  warning("Duplicate (wave, raw_name) pairs found:\n",
          paste(dupes$wave, dupes$raw_name, collapse = "\n"))
}

message("Crosswalk OK: ", nrow(crosswalk), " rows across ",
        length(unique(crosswalk$wave)), " waves.")
