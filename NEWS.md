# enterprisepanels 0.1.0

Initial release.

* `wbes_connect()`, `wbes_disconnect()`, `wbes_schema()`, `wbes_cache_dir()`,
  `wbes_db_path()`: DuckDB connection and schema management.
* `wbes_available()`, `wbes_download()`, `wbes_scrape_catalogue()`: data
  acquisition from the World Bank Microdata Library.
* `wbes_ingest()`: ingest downloaded zip archives into DuckDB with automatic
  variable harmonisation.
* `wbes_crosswalk()`, `wbes_harmonise_vars()`, `wbes_derive_fields()`:
  variable harmonisation across WBES waves 2006-2024.
* `wbes_firms()`, `wbes_filter_country()`, `wbes_filter_year()`,
  `wbes_collect()`, `wbes_coverage()`: dplyr-compatible query interface.
* `wbes_data()`: one-shot convenience function.
* Curated download catalogue for 20 priority countries, post-2013 waves.
* Harmonisation crosswalk covering 24 canonical variables across six waves.
* Panel linkage deferred to v0.2 (`panel_id` column exists as `NA`).
