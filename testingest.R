test_that("wbes_ingest reads the test fixture zip and inserts rows", {
  con <- make_test_con()
  on.exit(wbes_disconnect(con))

  fix_dir <- fixture_dir()
  result <- wbes_ingest(con, src_dir = fix_dir, countries = "TST", years = 2019)

  expect_s3_class(result, "data.frame")
  expect_equal(nrow(result), 1)
  expect_equal(result$iso3, "TST")
  expect_equal(result$year, 2019)

  n <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM firms WHERE iso3 = 'TST'")$n
  expect_gt(n, 0)
})

test_that("wbes_ingest is idempotent when append = TRUE", {
  con <- make_test_con()
  on.exit(wbes_disconnect(con))

  fix_dir <- fixture_dir()
  wbes_ingest(con, src_dir = fix_dir, countries = "TST", years = 2019)
  n1 <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM firms")$n

  wbes_ingest(con, src_dir = fix_dir, countries = "TST", years = 2019)
  n2 <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM firms")$n

  expect_equal(n1, n2)
})

test_that("wbes_ingest populates the metadata table", {
  con <- make_test_con()
  on.exit(wbes_disconnect(con))

  fix_dir <- fixture_dir()
  wbes_ingest(con, src_dir = fix_dir, countries = "TST", years = 2019)

  meta <- DBI::dbGetQuery(con, "SELECT * FROM metadata WHERE iso3 = 'TST'")
  expect_equal(nrow(meta), 1)
  expect_equal(meta$year, 2019)
})

test_that("wbes_ingest warns and returns empty tibble when no zips found", {
  con <- make_test_con()
  on.exit(wbes_disconnect(con))

  tmp <- withr::local_tempdir()
  expect_warning(
    result <- wbes_ingest(con, src_dir = tmp),
    regexp = "No .zip files"
  )
  expect_equal(nrow(result), 0)
})

test_that("wbes_ingest with harmonise = TRUE produces canonical column names", {
  con <- make_test_con()
  on.exit(wbes_disconnect(con))

  fix_dir <- fixture_dir()
  wbes_ingest(con, src_dir = fix_dir, countries = "TST", harmonise = TRUE)

  # sampling_weight should be populated (harmonised from 'wt')
  result <- DBI::dbGetQuery(
    con, "SELECT sampling_weight FROM firms WHERE iso3 = 'TST' LIMIT 5"
  )
  expect_true(!all(is.na(result$sampling_weight)))
})

test_that("panel_id is NA after ingestion in v0.1", {
  con <- make_test_con()
  on.exit(wbes_disconnect(con))

  fix_dir <- fixture_dir()
  wbes_ingest(con, src_dir = fix_dir, countries = "TST")

  result <- DBI::dbGetQuery(
    con, "SELECT panel_id FROM firms WHERE iso3 = 'TST' LIMIT 3"
  )
  expect_true(all(is.na(result$panel_id)))
})
