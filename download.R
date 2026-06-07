#' Return available WBES country-year surveys
#'
#' Reads the curated URL lookup table shipped with the package. Optionally
#' filters by ISO3 country codes.
#'
#' @param countries Character vector of ISO3 country codes, or `NULL` to return
#'   all available entries.
#' @return A tibble with columns `iso3`, `country`, `year`, `wave`,
#'   `survey_id`, `file_id`, `url`, `format`.
#' @export
#' @examples
#' wbes_available()
#' wbes_available(countries = c("IND", "KEN"))
wbes_available <- function(countries = NULL) {
  path <- system.file(
    "extdata", "wbes_urls.csv",
    package = "enterprisepanels",
    mustWork = TRUE
  )
  tbl <- readr::read_csv(path, show_col_types = FALSE)
  if (!is.null(countries)) {
    countries <- toupper(countries)
    tbl <- dplyr::filter(tbl, .data$iso3 %in% countries)
    missing <- setdiff(countries, tbl$iso3)
    if (length(missing) > 0) {
      cli::cli_alert_warning("No entries found for: {.val {missing}}")
    }
  }
  tbl
}

#' Download WBES survey archives for given countries and years
#'
#' Downloads the raw zip archives from the World Bank Microdata Library.
#' Users must register a free account at
#' <https://microdata.worldbank.org/index.php/auth/register> before downloads
#' will succeed. The package does not store credentials.
#'
#' Files are saved to `dest_dir` as `{iso3}_{year}.zip`. Already-downloaded
#' files are skipped unless `overwrite = TRUE`.
#'
#' @param countries Character vector of ISO3 country codes.
#' @param years Integer vector of survey years, or `NULL` to download all
#'   available years for the requested countries.
#' @param dest_dir Directory to save downloaded zip files. Defaults to
#'   [wbes_cache_dir()].
#' @param overwrite Logical. Re-download files that already exist locally.
#' @param quiet Logical. Suppress progress messages.
#' @return Invisibly returns a character vector of paths to the downloaded
#'   (or pre-existing) files.
#' @export
wbes_download <- function(
    countries,
    years    = NULL,
    dest_dir = wbes_cache_dir(),
    overwrite = FALSE,
    quiet    = FALSE
) {
  rlang::check_installed("httr2")
  fs::dir_create(dest_dir)

  catalogue <- wbes_available(countries = countries)
  if (!is.null(years)) {
    catalogue <- dplyr::filter(catalogue, .data$year %in% years)
  }

  if (nrow(catalogue) == 0) {
    cli::cli_alert_warning("No matching surveys found in the catalogue.")
    return(invisible(character(0)))
  }

  paths <- character(nrow(catalogue))

  for (i in seq_len(nrow(catalogue))) {
    row  <- catalogue[i, ]
    dest <- fs::path(dest_dir, glue::glue("{row$iso3}_{row$year}.zip"))
    paths[i] <- dest

    if (fs::file_exists(dest) && !overwrite) {
      if (!quiet) cli::cli_alert_info("Skipping {row$iso3} {row$year} (already downloaded).")
      next
    }

    if (!quiet) cli::cli_alert_info("Downloading {row$country} {row$year} ...")

    tryCatch(
      {
        req <- httr2::request(row$url) |>
          httr2::req_headers(Accept = "application/zip") |>
          httr2::req_timeout(300) |>
          httr2::req_retry(max_tries = 3, backoff = ~ 5)

        httr2::req_perform(req, path = dest)

        if (!quiet) cli::cli_alert_success("Saved to {.path {dest}}")
      },
      error = function(e) {
        cli::cli_alert_warning(
          "Failed to download {row$iso3} {row$year}: {conditionMessage(e)}"
        )
        paths[i] <<- NA_character_
      }
    )
  }

  invisible(paths)
}

#' Scrape WBES catalogue for surveys not in the curated URL table
#'
#' Queries the World Bank Microdata Library API for WBES surveys matching the
#' given country codes. This is a fallback for countries or waves not yet
#' included in the bundled `wbes_urls.csv`. Results should be verified
#' manually before use.
#'
#' @param countries Character vector of ISO3 country codes.
#' @param base_url Base URL for the Microdata Library API.
#' @return A tibble with columns `iso3`, `country`, `year`, `survey_id`,
#'   matching the format of `wbes_available()`.
#' @export
wbes_scrape_catalogue <- function(
    countries,
    base_url = "https://microdata.worldbank.org/api/catalog"
) {
  rlang::check_installed("httr2")

  results <- purrr::map(toupper(countries), function(iso3) {
    url <- httr2::url_parse(base_url)
    req <- httr2::request(base_url) |>
      httr2::req_url_query(
        country    = iso3,
        collection = "enterprise_surveys",
        dtype      = 1,       # microdata
        ps         = 50,
        from       = 0
      ) |>
      httr2::req_retry(max_tries = 3)

    tryCatch(
      {
        resp <- httr2::req_perform(req)
        body <- httr2::resp_body_json(resp, simplifyVector = TRUE)
        surveys <- body$result$rows
        if (is.null(surveys) || length(surveys) == 0) return(NULL)

        tibble::tibble(
          iso3      = iso3,
          country   = surveys$nation %||% NA_character_,
          year      = as.integer(surveys$year_start),
          survey_id = as.character(surveys$id),
          title     = surveys$title %||% NA_character_
        )
      },
      error = function(e) {
        cli::cli_alert_warning("Catalogue scrape failed for {iso3}: {conditionMessage(e)}")
        NULL
      }
    )
  })

  purrr::map_dfr(results, identity)
}

# Null-coalescing helper (not exported)
`%||%` <- function(x, y) if (!is.null(x)) x else y
