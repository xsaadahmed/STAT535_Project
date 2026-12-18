# Build the shared analysis data and audit tables from the pinned Kaggle CSV.
# Run from the repository root. The verified director lookup is optional.
source("R/read_movies.R")

normalize_director <- function(x) {
  gsub("[[:space:]]+", " ", trimws(x))
}

parse_release <- function(released) {
  # Preserve the reported date precision. Only day-level entries get a full date.
  has_market <- !is.na(released) & grepl(" \\([^()]+\\)$", released)
  market <- rep(NA_character_, length(released))
  market[has_market] <- sub("^.* \\(([^()]+)\\)$", "\\1", released[has_market])
  text <- sub(" \\([^()]+\\)$", "", released)

  day <- grepl("^[A-Za-z]+ [0-9]{1,2}, [0-9]{4}$", text)
  month <- grepl("^[A-Za-z]+ [0-9]{4}$", text)
  year <- grepl("^[0-9]{4}$", text)
  date <- rep(as.Date(NA_character_), length(text))
  date[day] <- suppressWarnings(readr::parse_date(
    text[day], "%B %d, %Y", locale = readr::locale("en")
  ))
  month_date <- rep(as.Date(NA_character_), length(text))
  month_date[month] <- suppressWarnings(readr::parse_date(
    text[month], "%B %Y", locale = readr::locale("en")
  ))

  precision <- dplyr::case_when(
    !is.na(date) ~ "day",
    !is.na(month_date) ~ "month",
    year ~ "year",
    is.na(text) ~ "missing",
    TRUE ~ "unparsed"
  )
  known_month <- dplyr::coalesce(date, month_date)
  listed_year <- as.integer(format(known_month, "%Y"))
  listed_year[year] <- as.integer(text[year])
  listed_month <- as.integer(format(known_month, "%m"))

  data.frame(
    release_date = date,
    release_date_precision = precision,
    release_market = market,
    listed_release_year = listed_year,
    release_month = listed_month,
    release_quarter = (listed_month - 1L) %/% 3L + 1L
  )
}

budget_percentile <- function(budget) {
  (rank(budget, na.last = "keep", ties.method = "average") - 0.5) /
    sum(!is.na(budget))
}

read_director_birth_dates <- function(path) {
  if (!file.exists(path)) {
    return(data.frame(
      director = character(), director_birth_date = as.Date(character()),
      birth_date_source = character()
    ))
  }

  lookup <- readr::read_csv(
    path, col_types = readr::cols(.default = readr::col_character()),
    locale = readr::locale("en", encoding = "UTF-8"), na = c("", "NA"),
    name_repair = "check_unique"
  )
  readr::stop_for_problems(lookup)
  required <- c("director", "director_birth_date", "birth_date_source")
  if (!all(required %in% names(lookup))) {
    stop("Director birth dates need these columns: ", paste(required, collapse = ", "))
  }
  lookup <- lookup[required]
  lookup$director <- normalize_director(lookup$director)
  if (anyNA(lookup$director) || any(lookup$director == "") ||
      anyDuplicated(lookup$director)) {
    stop("Director birth dates need one nonblank, unique director key per row.")
  }

  date_text <- lookup$director_birth_date
  date <- suppressWarnings(readr::parse_date(date_text, "%Y-%m-%d"))
  valid <- !is.na(date) & !is.na(date_text) & format(date, "%Y-%m-%d") == date_text
  if (any(!valid)) {
    stop("Use a verified date in YYYY-MM-DD format for every lookup row.")
  }
  if (any(!grepl("^https://[^[:space:]/]+[^[:space:]]*$", lookup$birth_date_source))) {
    stop("Every birth date needs an HTTPS source URL.")
  }
  lookup$director_birth_date <- date
  lookup
}

add_director_ages <- function(movies, lookup) {
  # Keep every film and allow at most one verified lookup row per director.
  integrated <- dplyr::left_join(
    movies, lookup, by = "director", relationship = "many-to-one", na_matches = "never"
  )
  birth <- integrated$director_birth_date
  release <- integrated$release_date
  status <- dplyr::case_when(
    is.na(integrated$director) ~ "director_missing",
    is.na(birth) ~ "birth_date_unavailable",
    is.na(release) ~ "release_day_unavailable",
    release < birth ~ "release_before_birth",
    TRUE ~ "available"
  )
  # Count completed birthdays at release and leave age missing if dates are unusable.
  age <- as.integer(format(release, "%Y")) - as.integer(format(birth, "%Y")) -
    (format(release, "%m%d") < format(birth, "%m%d"))
  age[status != "available"] <- NA_integer_
  integrated$director_age <- age
  integrated$director_age_status <- status
  integrated
}

summarize_missing_finances <- function(movies) {
  # Use records remaining after the 2020 exclusion as the missingness denominator.
  groups <- dplyr::bind_rows(
    dplyr::mutate(movies, dimension = "overall", group = "all"),
    dplyr::mutate(movies, dimension = "year", group = as.character(year)),
    dplyr::mutate(movies, dimension = "genre", group = genre)
  )

  dplyr::summarise(
    groups,
    n_movies = dplyr::n(),
    n_excluded_2020 = sum(exclude_2020),
    n_pre_2020 = sum(!exclude_2020),
    n_budget_unusable_pre_2020 = sum(!exclude_2020 & budget_status != "valid"),
    n_gross_unusable_pre_2020 = sum(!exclude_2020 & gross_status != "valid"),
    n_financials_unusable_pre_2020 = sum(!exclude_2020 & !financial_eligible),
    share_financials_unusable_pre_2020 = dplyr::if_else(
      n_pre_2020 > 0L, n_financials_unusable_pre_2020 / n_pre_2020, NA_real_
    ),
    n_financial_eligible = sum(financial_eligible),
    n_financial_with_director_age = sum(financial_eligible & !is.na(director_age)),
    n_release_year_disagrees = sum(release_year_disagrees, na.rm = TRUE),
    .by = c(dimension, group)
  )
}

prepare_movies <- function(
  birth_dates_path = file.path("data", "external", "director_birth_dates.csv"),
  output_dir = file.path("data", "processed")
) {
  movies <- dplyr::mutate(read_movies(), dplyr::across(where(is.character), trimws))
  movies$director <- normalize_director(movies$director)
  movies$movie_id <- sprintf("kaggle-v2-%04d", seq_len(nrow(movies)))
  movies <- dplyr::relocate(movies, movie_id)
  movies <- dplyr::bind_cols(movies, parse_release(movies$released))
  # Preserve eligibility flags in the full table so exclusions remain auditable.
  movies <- dplyr::mutate(
    movies,
    release_year_disagrees = listed_release_year != year,
    exclude_2020 = year == 2020L | dplyr::coalesce(listed_release_year == 2020L, FALSE),
    budget_status = dplyr::case_when(
      is.na(budget) ~ "missing", is.finite(budget) & budget > 0 ~ "valid", TRUE ~ "invalid"
    ),
    gross_status = dplyr::case_when(
      is.na(gross) ~ "missing", is.finite(gross) & gross > 0 ~ "valid", TRUE ~ "invalid"
    ),
    budget = dplyr::if_else(budget_status == "valid", budget, NA_real_),
    gross = dplyr::if_else(gross_status == "valid", gross, NA_real_),
    runtime = dplyr::if_else(is.finite(runtime) & runtime > 0, runtime, NA_real_),
    financial_eligible = !exclude_2020 & !is.na(budget) & !is.na(gross),
    gross_to_budget = dplyr::if_else(financial_eligible, gross / budget, NA_real_),
    financial_success = gross_to_budget >= 2.5
  )
  # Rank eligible-year positive budgets within catalog year, including films without gross.
  movies <- dplyr::mutate(
    movies,
    budget_percentile = budget_percentile(replace(budget, exclude_2020, NA_real_)),
    .by = year
  )
  movies$budget_tier <- ordered(
    dplyr::case_when(
      is.na(movies$budget_percentile) ~ NA_character_,
      movies$budget_percentile <= 1 / 3 ~ "low",
      movies$budget_percentile <= 2 / 3 ~ "medium",
      TRUE ~ "high"
    ),
    levels = c("low", "medium", "high")
  )

  birth_dates <- read_director_birth_dates(birth_dates_path)
  if (any(!birth_dates$director %in% movies$director)) {
    unknown <- setdiff(birth_dates$director, movies$director)
    stop("Unrecognized director keys: ", paste(head(unknown, 5L), collapse = ", "))
  }
  movies <- add_director_ages(movies, birth_dates)
  financial <- dplyr::filter(movies, financial_eligible)
  audit <- summarize_missing_finances(movies)
  lookup <- movies |>
    dplyr::filter(!is.na(director)) |>
    dplyr::summarise(
      n_films = dplyr::n(), n_financial_films = sum(financial_eligible),
      example_title = dplyr::first(name), example_year = dplyr::first(year),
      .by = director
    ) |>
    dplyr::arrange(dplyr::desc(n_financial_films), director)

  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  saveRDS(movies, file.path(output_dir, "movies_clean.rds"))
  saveRDS(financial, file.path(output_dir, "movies_financial.rds"))
  readr::write_csv(audit, file.path(output_dir, "missing_financial_data.csv"))
  readr::write_csv(lookup, file.path(output_dir, "director_lookup.csv"))
  message("Prepared ", nrow(movies), " cleaned records and ", nrow(financial),
          " financial records. Director age is available for ",
          sum(!is.na(financial$director_age)), " financial records.")
  invisible(list(movies = movies, financial = financial, audit = audit, lookup = lookup))
}

if (sys.nframe() == 0L) {
  prepare_movies()
}
