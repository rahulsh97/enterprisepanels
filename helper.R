# Shared test helpers

#' Open an in-memory DuckDB connection with schema initialised
make_test_con <- function() {
  con <- wbes_connect(":memory:")
  wbes_schema(con)
  con
}

#' Path to the bundled test fixture directory
fixture_dir <- function() {
  system.file("extdata", "test_fixture", package = "enterprisepanels", mustWork = TRUE)
}

#' Insert a minimal set of fake firm rows into the firms table
insert_fake_firms <- function(con, iso3 = "TST", year = 2019, n = 5) {
  df <- tibble::tibble(
    survey_id      = NA_character_,
    country        = "Testland",
    iso3           = iso3,
    year           = year,
    idstd          = as.character(seq_len(n)),
    panel_id       = NA_character_,
    l_emp_perm     = runif(n, 5, 200),
    l_emp_temp     = runif(n, 0, 50),
    l_emp_total    = runif(n, 5, 250),
    l_fem_perm     = runif(n, 0, 100),
    l_fem_share    = runif(n, 0, 1),
    d_sales        = runif(n, 1e4, 1e7),
    d_export_pct   = runif(n, 0, 100),
    d_export_yn    = sample(0:1, n, replace = TRUE),
    d_direct_exp   = runif(n, 0, 50),
    d_indir_exp    = runif(n, 0, 50),
    k_fin_obstacle = sample(0:4, n, replace = TRUE),
    k_bank_loan    = sample(0:1, n, replace = TRUE),
    k_overdraft    = sample(0:1, n, replace = TRUE),
    k_working_cap  = NA_character_,
    c_outages_n    = rpois(n, 5),
    c_outage_hrs   = runif(n, 0, 50),
    c_generator    = sample(0:1, n, replace = TRUE),
    j_gift_tax     = sample(0:1, n, replace = TRUE),
    j_gift_contract = sample(0:1, n, replace = TRUE),
    j_bribe_pct    = runif(n, 0, 20),
    b_fem_owner    = sample(0:1, n, replace = TRUE),
    b_fem_top_mgr  = sample(0:1, n, replace = TRUE),
    b_firm_age     = runif(n, 1, 50),
    sampling_weight = runif(n, 0.5, 3)
  )
  duckdb::duckdb_register(con, "__test_staging__", df, overwrite = TRUE)
  DBI::dbExecute(con, "
    INSERT INTO firms SELECT * FROM __test_staging__
    ON CONFLICT (iso3, year, idstd) DO NOTHING
  ")
  duckdb::duckdb_unregister(con, "__test_staging__")
  invisible(df)
}
