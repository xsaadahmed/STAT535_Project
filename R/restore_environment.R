restore_environment <- function() {
  if (.Platform$OS.type == "windows" && identical(getOption("pkgType"), "both")) {
    previous <- options(pkgType = "win.binary")
    on.exit(options(previous), add = TRUE)
  }

  renv::restore(prompt = FALSE)
  stopifnot(renv::status()$synchronized)
}

restore_environment()
