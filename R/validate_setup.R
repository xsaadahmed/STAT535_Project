project <- read.dcf("DESCRIPTION", fields = "Imports")
packages <- trimws(strsplit(project[1L, "Imports"], ",", fixed = TRUE)[[1L]])
for (package in packages) {
  if (!requireNamespace(package, quietly = TRUE)) {
    stop("Could not load ", package,
         ". Run source('R/restore_environment.R') from the project root.", call. = FALSE)
  }
}

source("R/read_movies.R")
movies <- read_movies()
message("Setup passed. Imported ", nrow(movies), " movies and ", ncol(movies), " columns.")
