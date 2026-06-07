#' Ingest raw WBES files into the DuckDB database
#'
#' Reads downloaded zip archives from `src_dir`, applies variable harmonisation,
#' derives canonical fields, and writes records to the `firms` and `metadata`
#' tables in the database. Existing rows with the same `(iso3, year, idstd)`
#' primary key are ignored (not overwritten) unless `append = FALSE`.
#'
#' @param con A `DBIConnection` returned by [wbes_connect()].
#' @param src_dir Directory containing downloaded `.zip` archives. Defaults to
#'   [wbes_cache_dir()].
#' @param countries Character vector of ISO3 codes to ingest, or `NULL` for all
#'   zip files found in `src_dir`.
#' @param years Integer vector of years to ingest, or `NULL` for all years.
#' @param harmonise Logical. Apply [wbes_harmonise_vars()] and
#'   [wbes_derive_fields()] before writing to DuckDB.
#' @param append Logical. If `FALSE`, truncate the `firms` table before
#'   writing.
#' @return Invisibly returns a tibble summarising what was ingested (one row
#'   per file).
#' @export
wbes_ingest <- function(
    con,
    src_dir   = wbes_cache_dir(),
    countries = NULL,
    years     = NULL,
    harmonise = TRUE,
    append    = TRUE
) {
  zips <- fs::dir_ls(src_dir, glob = "*.zip")

  if (length(zips) == 0) {
    cli::cli_alert_warning("No .zip files found in {.path {src_dir}}.")
    return(invisible(tibble::tibble()))
  }

  # Filter to requested countries/years using filename convention {ISO3}_{YEAR}.zip
  zips <- .filter_zips(zips, countries, years)

  if (length(zips) == 0) {
    cli::cli_alert_warning("No matching files after filtering.")
    return(invisible(tibble::tibble()))
  }

  if (!append) {
    DBI::dbExecute(con, "DELETE FROM firms")
    DBI::dbExecute(con, "DELETE FROM metadata")
  }

  summary_rows <- purrr::map(zips, function(zip_path) {
    .ingest_one_zip(con, zip_path, harmonise = harmonise)
  })

  result <- purrr::map_dfr(summary_rows, identity)
  cli::cli_alert_success("Ingestion complete: {nrow(result)} file(s) processed.")
  invisible(result)
}

# ---------- internal helpers --------------------------------------------------

.filter_zips <- function(zips, countries, years) {
  bases <- fs::path_ext_remove(fs::path_file(zips))
  parts <- strsplit(bases, "_")

  keep <- vapply(parts, function(p) {
    if (length(p) < 2) return(FALSE)
    iso  <- toupper(p[[1]])
    yr   <- suppressWarnings(as.integer(p[[2]]))
    country_ok <- is.null(countries) || iso %in% toupper(countries)
    year_ok    <- is.null(years)     || (!is.na(yr) && yr %in% years)
    country_ok && year_ok
  }, logical(1))

  zips[keep]
}

.ingest_one_zip <- function(con, zip_path, harmonise) {
  base  <- fs::path_ext_remove(fs::path_file(zip_path))
  parts <- strsplit(base, "_")[[1]]
  iso3  <- toupper(parts[[1]])
  year  <- as.integer(parts[[2]])

  cli::cli_alert_info("Processing {iso3} {year} from {.path {zip_path}} ...")

  tmp <- tempfile()
  on.exit(unlink(tmp, recursive = TRUE))
  dir.create(tmp)

  tryCatch(
    utils::unzip(zip_path, exdir = tmp),
    error = function(e) {
      cli::cli_alert_warning("Failed to unzip {zip_path}: {conditionMessage(e)}")
      return(NULL)
    }
  )

  raw_file <- .find_data_file(tmp)
  if (is.null(raw_file)) {
    cli::cli_alert_warning("No recognised data file in {zip_path}. Skipping.")
    return(NULL)
  }

  df <- .read_raw_file(raw_file)
  if (is.null(df)) return(NULL)

  # Ensure idstd column exists
  if (!"idstd" %in% names(df)) {
    df$idstd <- as.character(seq_len(nrow(df)))
  } else {
    df$idstd <- as.character(df$idstd)
  }

  # Guess wave from year
  wave <- .year_to_wave(year)

  if (harmonise) {
    df <- wbes_harmonise_vars(df, wave = wave)
    df <- wbes_derive_fields(df)
  }

  # Add required key columns
  df$iso3    <- iso3
  df$year    <- year
  df$country <- .iso3_to_name(iso3)
  if (!"survey_id" %in% names(df)) df$survey_id <- NA_character_

  # Select only columns present in the firms schema
  firm_cols <- DBI::dbGetQuery(
    con,
    "SELECT column_name FROM information_schema.columns WHERE table_name = 'firms'"
  )$column_name

  df <- df[, intersect(names(df), firm_cols), drop = FALSE]

  # Pad missing canonical columns with NA
  missing_cols <- setdiff(firm_cols, names(df))
  for (col in missing_cols) df[[col]] <- NA

  n_before <- DBI::dbGetQuery(
    con,
    glue::glue("SELECT COUNT(*) AS n FROM firms WHERE iso3 = '{iso3}' AND year = {year}")
  )$n

  # Register the data frame as a temporary DuckDB view, then INSERT with
  # conflict handling on the (iso3, year, idstd) primary key.
  duckdb::duckdb_register(con, "__ep_staging__", df, overwrite = TRUE)
  on.exit(
    tryCatch(duckdb::duckdb_unregister(con, "__ep_staging__"), error = function(e) NULL),
    add = TRUE
  )
  DBI::dbExecute(con, "
    INSERT INTO firms
    SELECT * FROM __ep_staging__
    ON CONFLICT (iso3, year, idstd) DO NOTHING
  ")

  n_after <- DBI::dbGetQuery(
    con,
    glue::glue("SELECT COUNT(*) AS n FROM firms WHERE iso3 = '{iso3}' AND year = {year}")
  )$n
  n_inserted <- n_after - n_before

  # Write metadata (upsert: update row count on re-ingest)
  country_name <- .iso3_to_name(iso3)
  DBI::dbExecute(con, glue::glue("
    INSERT INTO metadata (iso3, country, year, wave, n_obs, raw_file, ingested_at)
    VALUES ('{iso3}', '{country_name}', {year}, '{wave}', {n_inserted},
            '{raw_file}', current_timestamp)
    ON CONFLICT (iso3, year) DO UPDATE SET
      n_obs       = excluded.n_obs,
      raw_file    = excluded.raw_file,
      ingested_at = excluded.ingested_at
  "))

  cli::cli_alert_success("{iso3} {year}: {n_inserted} rows inserted.")

  tibble::tibble(
    iso3      = iso3,
    year      = year,
    n_rows    = nrow(df),
    n_inserted = n_inserted,
    raw_file  = raw_file
  )
}

.find_data_file <- function(dir) {
  # Prefer .dta (Stata), fall back to .csv, then .sav
  for (ext in c("dta", "csv", "sav")) {
    hits <- fs::dir_ls(dir, glob = glue::glue("*.{ext}"), recurse = TRUE)
    if (length(hits) > 0) return(hits[[1]])
  }
  NULL
}

.read_raw_file <- function(path) {
  ext <- tolower(fs::path_ext(path))
  tryCatch(
    switch(ext,
      dta = haven::read_dta(path, encoding = "latin1"),
      csv = readr::read_csv(path, show_col_types = FALSE),
      sav = haven::read_sav(path, encoding = "latin1"),
      {
        cli::cli_alert_warning("Unsupported file extension: {ext}")
        NULL
      }
    ),
    error = function(e) {
      cli::cli_alert_warning("Could not read {path}: {conditionMessage(e)}")
      NULL
    }
  )
}

.year_to_wave <- function(year) {
  cuts <- c(2006, 2009, 2013, 2016, 2019, 2024, Inf)
  labs <- c("2006", "2009", "2013", "2016", "2019", "2024")
  labs[findInterval(year, cuts)]
}

.iso3_to_name <- function(iso3) {
  lkp <- system.file("extdata", "wbes_urls.csv", package = "enterprisepanels")
  if (!nzchar(lkp)) return(iso3)
  tbl <- readr::read_csv(lkp, show_col_types = FALSE)
  match <- tbl$country[match(toupper(iso3), toupper(tbl$iso3))]
  if (is.na(match)) iso3 else match
}
