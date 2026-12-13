source("R/prepare_movies.R")

validate_preparation <- function() {
  scratch <- tempfile("stat535-data-")
  dir.create(scratch)
  on.exit(unlink(scratch, recursive = TRUE), add = TRUE)
  dob_file <- file.path(scratch, "director_birth_dates.csv")
  baseline <- prepare_movies(dob_file, file.path(scratch, "baseline"))
  movies <- baseline$movies
  financial <- baseline$financial
  overall <- baseline$audit[baseline$audit$dimension == "overall", ]

  stopifnot(
    nrow(movies) == 7668L,
    !anyDuplicated(movies$movie_id),
    sum(movies$exclude_2020) == 32L,
    sum(movies$release_year_disagrees, na.rm = TRUE) == 1324L,
    overall$n_financials_unusable_pre_2020 == 2211L,
    nrow(financial) == 5425L,
    identical(financial$movie_id, movies$movie_id[movies$financial_eligible]),
    !any(financial$year == 2020L | financial$listed_release_year == 2020L, na.rm = TRUE),
    all(is.finite(financial$gross_to_budget) & financial$gross_to_budget > 0),
    identical(financial$financial_success, financial$gross_to_budget >= 2.5),
    !anyNA(financial$budget_tier),
    all(is.na(movies$director_age)),
    all(is.na(movies$release_date[movies$release_date_precision != "day"])),
    identical(budget_percentile(c(10, 10, 30, NA_real_)), c(1 / 3, 1 / 3, 5 / 6, NA_real_))
  )

  release <- parse_release(c("June 14, 2000 (France)", "June 2000", "2000", NA))
  stopifnot(
    identical(release$release_date_precision, c("day", "month", "year", "missing")),
    identical(release$release_month, c(6L, 6L, NA_integer_, NA_integer_)),
    identical(release$release_market, c("France", NA_character_, NA_character_, NA_character_))
  )

  synthetic_director <- data.frame(
    director = financial$director[1L], director_birth_date = "1950-07-01",
    birth_date_source = "https://example.org/synthetic-test"
  )
  readr::write_csv(synthetic_director, dob_file)
  lookup <- read_director_birth_dates(dob_file)
  example_films <- data.frame(
    director = c(rep(synthetic_director$director, 4L), "Unknown director"),
    release_date = as.Date(c("2000-06-30", "2000-07-01", NA, "1949-12-31", "2000-07-01"))
  )
  example <- add_director_ages(example_films, lookup)
  stopifnot(
    identical(example$director_age, c(49L, 50L, NA_integer_, NA_integer_, NA_integer_)),
    identical(example$director_age_status, c("available", "available", "release_day_unavailable",
                                           "release_before_birth", "birth_date_unavailable"))
  )

  integrated <- prepare_movies(dob_file, file.path(scratch, "integrated"))
  stopifnot(
    identical(integrated$financial$movie_id, financial$movie_id),
    any(!is.na(integrated$financial$director_age)),
    all(is.na(integrated$financial$director_age[
      integrated$financial$director != synthetic_director$director
    ])),
    identical(integrated$financial, readRDS(file.path(scratch, "integrated", "movies_financial.rds")))
  )

  readr::write_csv(rbind(synthetic_director, synthetic_director), dob_file)
  failure <- tryCatch(read_director_birth_dates(dob_file), error = conditionMessage)
  stopifnot(is.character(failure), grepl("unique director key", failure, fixed = TRUE))
  message("Preparation checks passed for the source data and director join.")
}

validate_preparation()
