#' Return the built-in variable harmonisation crosswalk
#'
#' Reads the crosswalk table shipped in `inst/extdata/wbes_harmonisation.csv`
#' and returns it as a tibble. The crosswalk maps wave-specific raw column
#' names to canonical column names used in the `firms` table.
#'
#' @return A tibble with columns `wave`, `raw_name`, `canonical`, `label`,
#'   `unit`.
#' @export
wbes_crosswalk <- function() {
  path <- system.file(
    "extdata", "wbes_harmonisation.csv",
    package = "enterprisepanels",
    mustWork = TRUE
  )
  readr::read_csv(path, show_col_types = FALSE)
}

#' Harmonise variable names in a raw WBES data frame
#'
#' Renames columns to their canonical names using the crosswalk table. Columns
#' not present in the crosswalk are retained with their original names and a
#' warning is emitted listing unrecognised columns.
#'
#' @param df A data frame of raw WBES microdata.
#' @param wave Character. Survey wave label used to filter the crosswalk (e.g.
#'   `"2013"`, `"2016"`, `"2019"`). If `NULL`, all crosswalk rows are used and
#'   first match wins.
#' @param crosswalk A tibble as returned by [wbes_crosswalk()]. Supply to
#'   override the built-in crosswalk.
#' @return A data frame with harmonised column names.
#' @export
wbes_harmonise_vars <- function(df, wave = NULL, crosswalk = wbes_crosswalk()) {
  if (!is.null(wave)) {
    crosswalk <- dplyr::filter(crosswalk, .data$wave == .env$wave)
  }

  mapping <- stats::setNames(crosswalk$raw_name, crosswalk$canonical)
  # invert: raw_name -> canonical
  inv <- stats::setNames(crosswalk$canonical, crosswalk$raw_name)

  matched   <- intersect(names(df), names(inv))
  unmatched <- setdiff(
    names(df),
    c(names(inv), c("idstd", "a0", "a1", "wt", "weight", "strata", "panel_id"))
  )

  if (length(unmatched) > 0) {
    cli::cli_alert_warning(
      "Unrecognised columns retained unchanged: {.val {unmatched}}"
    )
  }

  rename_vec <- inv[matched]
  dplyr::rename(df, !!!rename_vec)
}

#' Derive canonical firm-level fields from a harmonised data frame
#'
#' After [wbes_harmonise_vars()] renames columns, this function computes
#' derived fields (e.g. `l_emp_total` from permanent + temporary counts,
#' `d_export_pct` from direct + indirect shares) and standardises weight
#' column naming.
#'
#' @param df A data frame that has already been passed through
#'   [wbes_harmonise_vars()].
#' @return A data frame with derived columns added or filled.
#' @export
wbes_derive_fields <- function(df) {
  # Total employment from components when not directly reported
  if (!"l_emp_total" %in% names(df)) {
    perm <- if ("l_emp_perm" %in% names(df)) df$l_emp_perm else NA_real_
    temp <- if ("l_emp_temp" %in% names(df)) df$l_emp_temp else NA_real_
    df$l_emp_total <- perm + temp
  }

  # Export share from direct + indirect when aggregate not present
  if (!"d_export_pct" %in% names(df)) {
    dir <- if ("d_direct_exp" %in% names(df)) df$d_direct_exp else NA_real_
    ind <- if ("d_indir_exp"  %in% names(df)) df$d_indir_exp  else NA_real_
    df$d_export_pct <- dir + ind
  }

  # Canonical weight column
  weight_candidates <- c("wt", "weight", "stratum_weight", "wt_final")
  for (wc in weight_candidates) {
    if (wc %in% names(df) && !"sampling_weight" %in% names(df)) {
      df$sampling_weight <- df[[wc]]
      break
    }
  }
  if (!"sampling_weight" %in% names(df)) {
    df$sampling_weight <- NA_real_
  }

  # panel_id placeholder
  if (!"panel_id" %in% names(df)) {
    df$panel_id <- NA_character_
  }

  df
}
