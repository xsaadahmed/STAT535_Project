# Use the Windows binaries for the locked packages when R defaults to both sources.
if (.Platform$OS.type == "windows" && identical(getOption("pkgType"), "both")) {
  options(pkgType = "win.binary")
}

source("renv/activate.R")
