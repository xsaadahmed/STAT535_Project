project <- read.dcf("DESCRIPTION", fields = "Imports")
packages <- trimws(strsplit(project[1L, "Imports"], ",", fixed = TRUE)[[1L]])
for (package in packages) {
  if (!requireNamespace(package, quietly = TRUE)) {
    stop("Could not load ", package,
         ". Run source('R/restore_environment.R') from the project root.", call. = FALSE)
  }
}

csv <- file.path("data", "raw", "movies.csv")
if (!file.exists(csv)) {
  stop("Missing ", csv, ". Run this check from the project root.", call. = FALSE)
}

movies <- readr::read_csv(
  csv,
  col_types = readr::cols(
    .default = readr::col_character(),
    year = readr::col_integer(),
    score = readr::col_double(),
    votes = readr::col_double(),
    budget = readr::col_double(),
    gross = readr::col_double(),
    runtime = readr::col_double()
  )
)
readr::stop_for_problems(movies)

expected_columns <- c(
  "name", "rating", "genre", "year", "released", "score", "votes", "director",
  "writer", "star", "country", "budget", "gross", "company", "runtime"
)
stopifnot(
  identical(names(movies), expected_columns),
  nrow(movies) == 7668L,
  identical(range(movies$year), c(1980L, 2020L))
)
message("Setup passed. Imported ", nrow(movies), " movies and ", ncol(movies), " columns.")
