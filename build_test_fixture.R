# Build the minimal test fixture used by testthat tests.
# Creates inst/extdata/test_fixture/TST_2019.csv -- a synthetic WBES-like
# dataset for a fictional country (TST) in wave 2019.
# Run from package root: source("data-raw/build_test_fixture.R")

set.seed(42)
n <- 30

fixture <- data.frame(
  idstd          = sprintf("TST%04d", seq_len(n)),
  a0             = "TST",
  a1             = 2019,
  # Employment (raw names, pre-harmonisation)
  l1             = round(runif(n, 5, 300)),
  l30            = round(runif(n, 0, 80)),
  l3             = round(runif(n, 0, 150)),
  # Sales / exports
  d2             = round(runif(n, 50000, 5e7), -3),
  d3             = sample(0:1, n, replace = TRUE),
  d3a            = round(runif(n, 0, 60), 1),
  d3b            = round(runif(n, 0, 30), 1),
  # Finance
  k30            = sample(0:4, n, replace = TRUE),
  k8             = sample(0:1, n, replace = TRUE),
  k3             = sample(0:1, n, replace = TRUE),
  # Infrastructure
  c30a           = rpois(n, 3),
  c30b           = round(runif(n, 0, 40), 1),
  c30e           = sample(0:1, n, replace = TRUE),
  # Corruption
  j2             = sample(0:1, n, replace = TRUE),
  j5             = sample(0:1, n, replace = TRUE),
  j6             = round(runif(n, 0, 15), 1),
  # Firm characteristics
  b4             = sample(0:1, n, replace = TRUE),
  b7a            = sample(0:1, n, replace = TRUE),
  b5             = round(runif(n, 1, 50)),
  # Weight
  wt             = round(runif(n, 0.5, 3.5), 4),
  stringsAsFactors = FALSE
)

dir.create("inst/extdata/test_fixture", showWarnings = FALSE, recursive = TRUE)
write.csv(fixture, "inst/extdata/test_fixture/TST_2019.csv", row.names = FALSE)
message("Fixture written: ", nrow(fixture), " rows.")
