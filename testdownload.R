test_that("wbes_available returns a tibble with required columns", {
  tbl <- wbes_available()
  expect_s3_class(tbl, "data.frame")
  expect_true(all(c("iso3", "country", "year", "wave", "url") %in% names(tbl)))
  expect_gt(nrow(tbl), 0)
})

test_that("wbes_available filters by country correctly", {
  tbl <- wbes_available(countries = c("IND", "KEN"))
  expect_true(all(tbl$iso3 %in% c("IND", "KEN")))
})

test_that("wbes_available returns empty tibble for unknown country with warning", {
  expect_warning(
    tbl <- wbes_available(countries = "XXX"),
    regexp = "No entries found"
  )
  expect_equal(nrow(tbl), 0)
})

test_that("wbes_available handles lowercase country codes", {
  tbl_upper <- wbes_available(countries = "IND")
  tbl_lower <- wbes_available(countries = "ind")
  expect_equal(nrow(tbl_upper), nrow(tbl_lower))
})

test_that("wbes_download skips already-downloaded files", {
  tmp <- withr::local_tempdir()
  # Pre-create a fake zip so the skip logic triggers
  iso3 <- wbes_available()$iso3[[1]]
  year <- wbes_available()$year[[1]]
  fake_zip <- file.path(tmp, paste0(iso3, "_", year, ".zip"))
  writeLines("fake", fake_zip)

  # Should not attempt a network request when file already exists
  expect_no_error(
    paths <- wbes_download(
      countries = iso3,
      years     = year,
      dest_dir  = tmp,
      overwrite = FALSE,
      quiet     = TRUE
    )
  )
  expect_true(fake_zip %in% paths)
})
