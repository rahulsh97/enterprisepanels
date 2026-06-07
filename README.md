# enterprisepanels

<!-- badges: start -->
[![R-CMD-check](https://github.com/rahulsh97/enterprisepanels/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/rahulsh97/enterprisepanels/actions/workflows/R-CMD-check.yaml)
[![CRAN status](https://www.r-pkg.org/badges/version/enterprisepanels)](https://CRAN.R-project.org/package=enterprisepanels)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
<!-- badges: end -->

enterprisepanels is an R package for working with World Bank Enterprise Survey
(WBES) public microdata. It downloads raw survey archives, stores them in a
local DuckDB database, harmonises variable names across waves, and exposes a
dplyr-compatible interface for cross-country firm-level analysis.

The package follows the same design as
[ASI](https://github.com/rahulsh97/ASI),
[ASUSE](https://github.com/rahulsh97/ASUSE), and
[PLFS](https://github.com/rahulsh97/PLFS): DuckDB as the backend, explicit
connection passing, tidyverse conventions throughout.

## Installation

```r
# install.packages("pak")
pak::pak("rahulsh97/enterprisepanels")
```

## Data access

Downloads require a free account on the
[World Bank Microdata Library](https://microdata.worldbank.org/index.php/auth/register).
The package does not store credentials. Log in via a browser before calling
`wbes_download()` -- the download URLs redirect through the authenticated session.

## Cache location

Raw files and the DuckDB database are stored in
`tools::R_user_dir("enterprisepanels", "cache")` by default. To use a
different location (e.g. a shared drive or a faster SSD) set the environment
variable `ENTERPRISEPANELS_DATA_DIR` before loading the package:

```r
Sys.setenv(ENTERPRISEPANELS_DATA_DIR = "/data/wbes")
library(enterprisepanels)
```

## Quick start

```r
library(enterprisepanels)

# See what surveys are available in the curated catalogue
wbes_available(countries = c("IND", "KEN", "BRA"))

# Download survey archives (requires Microdata Library account)
wbes_download(countries = c("IND", "KEN"))

# Ingest into a local DuckDB database
con <- wbes_connect(wbes_db_path())
wbes_schema(con)
wbes_ingest(con)

# Query with dplyr -- nothing is pulled into R until collect()
wbes_firms(con) |>
  wbes_filter_country(c("IND", "KEN")) |>
  dplyr::filter(year >= 2014) |>
  dplyr::select(country, year, l_emp_total, d_sales, d_export_pct, sampling_weight) |>
  wbes_collect()

wbes_disconnect(con)
```

Or use the one-shot convenience function, which handles download and ingestion
automatically if the data is not already in the database:

```r
df <- wbes_data(
  countries = c("IND", "KEN", "BRA"),
  vars      = c("l_emp_total", "d_sales", "d_export_pct", "sampling_weight")
)
```

## Harmonised variables (v0.1 scope)

The v0.1 release harmonises the following variable groups from the WBES core
questionnaire. Innovation and gender modules are planned for v0.2.

| Canonical name     | Topic              | Raw analogue          |
|--------------------|--------------------|-----------------------|
| `l_emp_perm`       | Employment         | l1, l1a               |
| `l_emp_temp`       | Employment         | l30, l30a             |
| `l_emp_total`      | Employment         | derived               |
| `l_fem_perm`       | Employment         | l3, l3a               |
| `l_fem_share`      | Employment         | derived               |
| `d_sales`          | Sales              | d2                    |
| `d_export_pct`     | Exports            | derived (d3a + d3b)   |
| `d_export_yn`      | Exports            | d3                    |
| `d_direct_exp`     | Exports            | d3a                   |
| `d_indir_exp`      | Exports            | d3b                   |
| `k_fin_obstacle`   | Finance            | k30                   |
| `k_bank_loan`      | Finance            | k8, k8a               |
| `k_overdraft`      | Finance            | k3                    |
| `c_outages_n`      | Infrastructure     | c30a                  |
| `c_outage_hrs`     | Infrastructure     | c30b                  |
| `c_generator`      | Infrastructure     | c30e                  |
| `j_gift_tax`       | Corruption         | j2                    |
| `j_gift_contract`  | Corruption         | j5                    |
| `j_bribe_pct`      | Corruption         | j6                    |
| `b_fem_owner`      | Firm characteristics | b4                  |
| `b_fem_top_mgr`    | Firm characteristics | b7a                 |
| `b_firm_age`       | Firm characteristics | b5                  |
| `sampling_weight`  | Survey design      | wt, weight, wt_final  |

See `vignette("harmonisation")` for wave-by-wave coverage.

## Survey weights

`wbes_firms()` returns unit-record data. Applying survey weights for
population-level inference is the caller's responsibility. The `sampling_weight`
column contains the harmonised design weight. For weighted tabulations,
[srvyr](https://github.com/gergness/srvyr) works directly with the collected
data frame:

```r
library(srvyr)
df |>
  as_survey_design(weights = sampling_weight) |>
  group_by(country) |>
  summarise(mean_emp = survey_mean(l_emp_total, na.rm = TRUE))
```

## Panel linkage

All firms are treated as cross-sectional records in v0.1. The `panel_id`
column exists in the schema but is populated as `NA`. Panel linkage across
waves is planned for v0.2.

## Related packages

- [ASI](https://github.com/rahulsh97/ASI): Annual Survey of Industries (India)
- [ASUSE](https://github.com/rahulsh97/ASUSE): Unorganised Sector Survey (India)
- [PLFS](https://github.com/rahulsh97/PLFS): Periodic Labour Force Survey (India)

## Citation

If you use enterprisepanels in published research, please cite both the
package and the underlying data:

World Bank (various years). Enterprise Surveys. Retrieved from
https://www.enterprisesurveys.org.

```r
citation("enterprisepanels")
```
