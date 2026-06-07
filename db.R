#' Return the default cache directory for enterprisepanels
#'
#' Respects the `ENTERPRISEPANELS_DATA_DIR` environment variable if set,
#' otherwise uses `tools::R_user_dir("enterprisepanels", "cache")`.
#'
#' @return A character string giving the path.
#' @export
#' @examples
#' wbes_cache_dir()
wbes_cache_dir <- function() {
  d <- getOption(
    "enterprisepanels.data_dir",
    default = tools::R_user_dir("enterprisepanels", "cache")
  )
  fs::dir_create(d)
  d
}

#' Return the canonical path for the local DuckDB database file
#'
#' @param dir Directory in which the database file lives. Defaults to
#'   [wbes_cache_dir()].
#' @return A character string giving the full path to the `.duckdb` file.
#' @export
#' @examples
#' wbes_db_path()
wbes_db_path <- function(dir = wbes_cache_dir()) {
  fs::path(dir, "enterprisepanels.duckdb")
}

#' Open a DuckDB connection to the enterprisepanels database
#'
#' Opens (or creates) a DuckDB database at `path`. Pass the returned connection
#' object to all other `wbes_*` functions. Close it with [wbes_disconnect()] when
#' done.
#'
#' @param path Path to the DuckDB file. Use `":memory:"` for a transient
#'   in-memory database. Defaults to [wbes_db_path()].
#' @param read_only Logical. Open the database in read-only mode.
#' @return A `DBIConnection` object.
#' @export
#' @examples
#' con <- wbes_connect(":memory:")
#' wbes_disconnect(con)
wbes_connect <- function(path = wbes_db_path(), read_only = FALSE) {
  rlang::check_installed("duckdb")
  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = path, read_only = read_only)
  cli::cli_alert_success("Connected to DuckDB at {.path {path}}")
  con
}

#' Close a DuckDB connection
#'
#' @param con A `DBIConnection` returned by [wbes_connect()].
#' @return Invisibly returns `NULL`.
#' @export
#' @examples
#' con <- wbes_connect(":memory:")
#' wbes_disconnect(con)
wbes_disconnect <- function(con) {
  DBI::dbDisconnect(con, shutdown = TRUE)
  cli::cli_alert_info("DuckDB connection closed.")
  invisible(NULL)
}

#' Create the standardised schema in a DuckDB database
#'
#' Creates the `firms`, `metadata`, and `harmonisation` tables if they do not
#' already exist. Safe to call on an existing database.
#'
#' @param con A `DBIConnection` returned by [wbes_connect()].
#' @return Invisibly returns `con`.
#' @export
wbes_schema <- function(con) {
  DBI::dbExecute(con, "
    CREATE TABLE IF NOT EXISTS firms (
      survey_id       VARCHAR,
      country         VARCHAR NOT NULL,
      iso3            VARCHAR NOT NULL,
      year            INTEGER NOT NULL,
      idstd           VARCHAR,
      panel_id        VARCHAR,

      -- Employment (L-series)
      l_emp_perm      DOUBLE,
      l_emp_temp      DOUBLE,
      l_emp_total     DOUBLE,
      l_fem_perm      DOUBLE,
      l_fem_share     DOUBLE,

      -- Sales and exports (D-series)
      d_sales         DOUBLE,
      d_export_pct    DOUBLE,
      d_export_yn     INTEGER,
      d_direct_exp    DOUBLE,
      d_indir_exp     DOUBLE,

      -- Finance (K-series)
      k_fin_obstacle  INTEGER,
      k_bank_loan     INTEGER,
      k_overdraft     INTEGER,
      k_working_cap   VARCHAR,

      -- Infrastructure: power outages (C-series)
      c_outages_n     DOUBLE,
      c_outage_hrs    DOUBLE,
      c_generator     INTEGER,

      -- Corruption (J-series)
      j_gift_tax      INTEGER,
      j_gift_contract INTEGER,
      j_bribe_pct     DOUBLE,

      -- Firm characteristics (B-series)
      b_fem_owner     INTEGER,
      b_fem_top_mgr   INTEGER,
      b_firm_age      DOUBLE,

      -- Sampling weight
      sampling_weight DOUBLE,

      PRIMARY KEY (iso3, year, idstd)
    )
  ")

  DBI::dbExecute(con, "
    CREATE TABLE IF NOT EXISTS metadata (
      iso3        VARCHAR NOT NULL,
      country     VARCHAR,
      year        INTEGER NOT NULL,
      survey_id   VARCHAR,
      wave        VARCHAR,
      n_obs       INTEGER,
      raw_file    VARCHAR,
      ingested_at TIMESTAMP DEFAULT current_timestamp,
      PRIMARY KEY (iso3, year)
    )
  ")

  DBI::dbExecute(con, "
    CREATE TABLE IF NOT EXISTS harmonisation (
      wave          VARCHAR NOT NULL,
      raw_name      VARCHAR NOT NULL,
      canonical     VARCHAR NOT NULL,
      label         VARCHAR,
      unit          VARCHAR,
      PRIMARY KEY (wave, raw_name)
    )
  ")

  cli::cli_alert_success("Schema initialised.")
  invisible(con)
}
