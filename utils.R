# Internal utilities -- not exported

#' @noRd
check_con <- function(con) {
  if (!inherits(con, "DBIConnection")) {
    rlang::abort("`con` must be a DBIConnection returned by `wbes_connect()`.")
  }
  invisible(con)
}

#' @noRd
check_iso3 <- function(x) {
  bad <- x[nchar(x) != 3]
  if (length(bad) > 0) {
    rlang::abort(c(
      "Country codes must be 3-letter ISO3 strings.",
      "x" = glue::glue("Invalid: {paste(bad, collapse = ', ')}")
    ))
  }
  invisible(toupper(x))
}
