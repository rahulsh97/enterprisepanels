test_that("wbes_firms returns a tbl_dbi object", {
  con <- make_test_con()
  on.exit(wbes_disconnect(con))

  tbl <- wbes_firms(con)
  expect_true(inherits(tbl, "tbl"))
})

test_that("wbes_filter_country filters to given ISO3 codes", {
  con <- make_test_con()
  on.exit(wbes_disconnect(con))

  insert_fake_firms(con, iso3 = "AAA", year = 2019)
  insert_fake_firms(con, iso3 = "BBB", year = 2019)

  result <- wbes_firms(con) |>
    wbes_filter_country("AAA") |>
    wbes_collect()

  expect_true(all(result$iso3 == "AAA"))
  expect_equal(nrow(result), 5)
})

test_that("wbes_filter_year filters to given years", {
  con <- make_test_con()
  on.exit(wbes_disconnect(con))

  insert_fake_firms(con, iso3 = "AAA", year = 2016)
  insert_fake_firms(con, iso3 = "AAA", year = 2019)

  result <- wbes_firms(con) |>
    wbes_filter_year(2016) |>
    wbes_collect()

  expect_true(all(result$year == 2016))
})

test_that("wbes_collect returns a tibble", {
  con <- make_test_con()
  on.exit(wbes_disconnect(con))

  insert_fake_firms(con)
  result <- wbes_firms(con) |> wbes_collect()
  expect_s3_class(result, "tbl_df")
})

test_that("wbes_coverage returns empty tibble on fresh database", {
  con <- make_test_con()
  on.exit(wbes_disconnect(con))

  result <- wbes_coverage(con)
  expect_s3_class(result, "data.frame")
  expect_equal(nrow(result), 0)
})

test_that("wbes_coverage reflects ingested surveys", {
  con <- make_test_con()
  on.exit(wbes_disconnect(con))

  fix_dir <- fixture_dir()
  wbes_ingest(con, src_dir = fix_dir, countries = "TST")
  cov <- wbes_coverage(con)

  expect_equal(nrow(cov), 1)
  expect_equal(cov$iso3, "TST")
  expect_equal(cov$year, 2019)
})

test_that("wbes_filter_country is case-insensitive", {
  con <- make_test_con()
  on.exit(wbes_disconnect(con))

  insert_fake_firms(con, iso3 = "IND", year = 2019)

  result_upper <- wbes_firms(con) |> wbes_filter_country("IND") |> wbes_collect()
  result_lower <- wbes_firms(con) |> wbes_filter_country("ind") |> wbes_collect()

  expect_equal(nrow(result_upper), nrow(result_lower))
})
