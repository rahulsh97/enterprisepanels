.onLoad <- function(libname, pkgname) {
  op <- options()
  op_ep <- list(
    enterprisepanels.data_dir = Sys.getenv(
      "ENTERPRISEPANELS_DATA_DIR",
      unset = tools::R_user_dir("enterprisepanels", "cache")
    )
  )
  toset <- !(names(op_ep) %in% names(op))
  if (any(toset)) options(op_ep[toset])
  invisible()
}
