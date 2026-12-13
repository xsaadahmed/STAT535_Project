read_movies <- function(path = file.path("data", "raw", "movies.csv")) {
  if (!file.exists(path)) {
    stop("Missing ", path, ". Run from the project root.", call. = FALSE)
  }

  movies <- readr::read_csv(
    path,
    col_types = readr::cols(
      .default = readr::col_character(),
      year = readr::col_integer(),
      score = readr::col_double(),
      votes = readr::col_double(),
      budget = readr::col_double(),
      gross = readr::col_double(),
      runtime = readr::col_double()
    ),
    locale = readr::locale("en", encoding = "UTF-8"),
    na = c("", "NA")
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
  movies
}
