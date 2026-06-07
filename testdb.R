test_that("wbes_cache_dir returns a string and creates the directory", {
  d <- wbes_cache_dir()
  expect_type(d, "character")
  expect_true(fs::dir_exists(d))
})

test_that("wbes_db_path returns a .duckdb path inside the cache dir", {
  p <- wbes_db_path()
  expect_true(grepl("\\.duckdb$", p))
})

test_that("wbes_connect and wbes_disconnect work on an in-memory DB", {
  con <- wbes_connect(":memory:")
  expect_s4_class(con, "DBIConnection")
  expect_no_error(wbes_disconnect(con))
})

test_that("wbes_schema creates the three expected tables", {
  con <- make_test_con()
  on.exit(wbes_disconnect(con))
  expect_true(DBI::dbExistsTable(con, "firms"))
  expect_true(DBI::dbExistsTable(con, "metadata"))
  expect_true(DBI::dbExistsTable(con, "harmonisation"))
})

test_that("wbes_schema is idempotent", {
  con <- make_test_con()
  on.exit(wbes_disconnect(con))
  expect_no_error(wbes_schema(con))
})

test_that("firms table has panel_id column", {
  con <- make_test_con()
  on.exit(wbes_disconnect(con))
  cols <- DBI::dbGetQuery(
    con,
    "SELECT column_name FROM information_schema.columns WHERE table_name = 'firms'"
  )$column_name
  expect_true("panel_id" %in% cols)
})

test_that("firms table has sampling_weight column", {
  con <- make_test_con()
  on.exit(wbes_disconnect(con))
  cols <- DBI::dbGetQuery(
    con,
    "SELECT column_name FROM information_schema.columns WHERE table_name = 'firms'"
  )$column_name
  expect_true("sampling_weight" %in% cols)
})
