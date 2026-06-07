test_that("wbes_crosswalk returns a data frame with required columns", {
  cw <- wbes_crosswalk()
  expect_s3_class(cw, "data.frame")
  expect_true(all(c("wave", "raw_name", "canonical", "label", "unit") %in% names(cw)))
  expect_gt(nrow(cw), 0)
})

test_that("wbes_crosswalk covers all six waves", {
  waves <- unique(wbes_crosswalk()$wave)
  expect_true(all(c("2006", "2009", "2013", "2016", "2019", "2024") %in% as.character(waves)))
})

test_that("wbes_harmonise_vars renames known raw columns", {
  df <- data.frame(l1 = 10, d2 = 5e5, wt = 1.2)
  result <- wbes_harmonise_vars(df, wave = "2019")
  expect_true("l_emp_perm" %in% names(result))
  expect_true("d_sales"    %in% names(result))
  expect_true("sampling_weight" %in% names(result))
  expect_false("l1" %in% names(result))
})

test_that("wbes_harmonise_vars retains unrecognised columns with a warning", {
  df <- data.frame(l1 = 10, foo_custom = 99)
  expect_warning(
    result <- wbes_harmonise_vars(df, wave = "2019"),
    regexp = "Unrecognised"
  )
  expect_true("foo_custom" %in% names(result))
})

test_that("wbes_derive_fields computes l_emp_total from components", {
  df <- data.frame(l_emp_perm = 100, l_emp_temp = 30)
  result <- wbes_derive_fields(df)
  expect_true("l_emp_total" %in% names(result))
  expect_equal(result$l_emp_total, 130)
})

test_that("wbes_derive_fields does not overwrite existing l_emp_total", {
  df <- data.frame(l_emp_perm = 100, l_emp_temp = 30, l_emp_total = 999)
  result <- wbes_derive_fields(df)
  expect_equal(result$l_emp_total, 999)
})

test_that("wbes_derive_fields adds panel_id as NA_character_", {
  df <- data.frame(l_emp_perm = 10)
  result <- wbes_derive_fields(df)
  expect_true("panel_id" %in% names(result))
  expect_true(is.na(result$panel_id))
})

test_that("wbes_derive_fields standardises weight column", {
  df <- data.frame(l_emp_perm = 10, wt = 1.5)
  result <- wbes_derive_fields(df)
  expect_true("sampling_weight" %in% names(result))
  expect_equal(result$sampling_weight, 1.5)
})
