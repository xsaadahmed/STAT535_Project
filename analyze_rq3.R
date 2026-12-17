# =============================================================================
# STAT 535 - RQ3: Can we predict financial success before release?
# Author: Kashish Jaimin Parekh
#
# Run from the project root:  Rscript RQ3/analyze_rq3.R
#
# Reuses the team code (not rewritten here):
#   R/prepare_movies.R     cleaning, eligibility, budget tiers, director-age join
#   data/director_dob.csv  scraped director birth dates (Mohammed)
# =============================================================================

source("R/prepare_movies.R")

# ---- 1. Integrate the scraped birth dates -----------------------------------
# The scrape contains placeholder dates. Wikidata returns January 1 when only a
# year, decade or century is known (e.g. 2000-01-01, 1901-01-01), and year-only
# Wikipedia hits were stored as July 1. Neither is a verified birth date, so we
# keep day-precision dates that are not January 1. (This also drops the few
# directors truly born on January 1.)
build_birth_date_file <- function(path) {
  dob <- readr::read_csv("data/director_dob.csv",
                         col_types = readr::cols(.default = readr::col_character()))
  dob$director <- normalize_director(dob$director)
  dated <- !is.na(dob$dob)
  placeholder <- dated & (dob$precision != "day" | grepl("-01-01$", dob$dob))
  keep <- dob[dated & !placeholder, ]
  readr::write_csv(data.frame(
    director = keep$director,
    director_birth_date = keep$dob,
    birth_date_source = sub("^http://", "https://", keep$url)
  ), path)
  list(directors = nrow(dob), not_found = sum(!dated),
       placeholder = sum(placeholder), kept = nrow(keep))
}

# ---- 2. Helpers --------------------------------------------------------------
# AUC = chance a random success gets a higher score than a random failure
auc <- function(y, p) {
  r <- rank(p)
  n1 <- sum(y); n0 <- sum(!y)
  (sum(r[y]) - n1 * (n1 + 1) / 2) / (n1 * n0)
}
brier <- function(y, p) mean((p - y)^2)   # mean squared error of probabilities

run_rq3 <- function(B = 5000L, seed = 535L) {
  work <- tempfile("rq3-"); dir.create(work)
  on.exit(unlink(work, recursive = TRUE))
  dob_file <- file.path(work, "director_birth_dates.csv")
  scrape <- build_birth_date_file(dob_file)
  prepared <- suppressMessages(prepare_movies(dob_file, work))
  films <- prepared$financial

  # Ages under 18 point to a wrong name match, so treat them as missing
  young <- which(films$director_age < 18)
  films$director_age[young] <- NA

  # ---- 3. Model data: pre-release information only --------------------------
  # score, votes and gross are known only after release, so they are left out
  vars <- c("financial_success", "budget_tier", "genre", "runtime",
            "release_month", "director_age")
  d <- films[stats::complete.cases(films[vars]), c("year", vars)]
  d$budget_tier <- factor(as.character(d$budget_tier), c("low", "medium", "high"))
  d$release_month <- factor(d$release_month, 1:12, month.abb)

  train <- d[d$year <= 2009, ]
  test  <- d[d$year >= 2010, ]

  # Pool rare genres, decided from the training years only
  counts <- table(train$genre)
  common <- names(counts[counts >= 50])
  pool <- function(g) stats::relevel(factor(ifelse(g %in% common, g, "Other")), "Comedy")
  train$genre <- pool(train$genre)
  test$genre  <- factor(pool(test$genre), levels(train$genre))

  # ---- 4. Fit on 1980-2009, score on 2010-2019 ------------------------------
  base <- stats::glm(financial_success ~ budget_tier + genre + runtime + release_month,
                     family = stats::binomial, data = train)
  full <- stats::update(base, . ~ . + director_age)
  y <- test$financial_success
  p_base <- stats::predict(base, test, type = "response")
  p_full <- stats::predict(full, test, type = "response")
  p_null <- rep(mean(train$financial_success), length(y))   # no predictors

  # ---- 5. Bootstrap the test films (models held fixed) ----------------------
  set.seed(seed)
  boot <- replicate(B, {
    i <- sample.int(length(y), replace = TRUE)
    a <- auc(y[i], p_base[i]); b <- auc(y[i], p_full[i])
    c(base = a, full = b, diff = b - a,
      brier_diff = brier(y[i], p_full[i]) - brier(y[i], p_base[i]))
  })
  ci <- apply(boot, 1, stats::quantile, c(0.025, 0.975))

  metrics <- data.frame(
    model = c("No predictors", "Without director age", "With director age"),
    auc = c(0.5, auc(y, p_base), auc(y, p_full)),
    brier = c(brier(y, p_null), brier(y, p_base), brier(y, p_full)),
    accuracy = c(mean(!y), mean((p_base >= 0.5) == y), mean((p_full >= 0.5) == y))
  )

  list(
    scrape = scrape, n_young = length(young), films = nrow(films),
    n_age = sum(!is.na(films$director_age)), model_films = nrow(d),
    train = train, test = test, base = base, full = full, common = common,
    p_full = p_full, metrics = metrics, ci = ci,
    lrt_p = stats::anova(base, full, test = "Chisq")[2, "Pr(>Chi)"],
    confusion = table(actual = y, predicted = factor(p_full >= 0.5, c(FALSE, TRUE)))
  )
}

if (sys.nframe() == 0L) {
  res <- run_rq3()
  dir.create("RQ3/results", showWarnings = FALSE)
  readr::write_csv(res$metrics, "RQ3/results/rq3_test_metrics.csv")
  odds <- summary(res$full)$coefficients
  readr::write_csv(data.frame(term = rownames(odds), odds_ratio = exp(odds[, 1]),
                              p_value = odds[, 4]),
                   "RQ3/results/rq3_coefficients.csv")
  print(res$scrape); print(res$metrics); print(res$ci); print(res$confusion)
  cat("films", res$films, "with age", res$n_age, "model", res$model_films,
      "train", nrow(res$train), mean(res$train$financial_success),
      "test", nrow(res$test), mean(res$test$financial_success),
      "young", res$n_young, "LRT p", res$lrt_p, "mean pred", mean(res$p_full), "\n")
  print(summary(res$full)$coefficients)
}
