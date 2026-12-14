estimate_budget_elasticity <- function(movies) {
  model <- stats::lm(log_gross ~ log_budget + factor(year), data = movies)
  estimate <- coef(model)[["log_budget"]]

  # Residualize log budget on the same year indicators as the full model.
  within_year_budget <- movies$log_budget - ave(movies$log_budget, movies$year)
  weights <- within_year_budget / sum(within_year_budget^2)
  score <- weights * residuals(model)

  # Cluster the coefficient's scores by year and apply the CR1 correction.
  year_scores <- rowsum(score, movies$year)
  n_years <- nrow(year_scores)
  n_films <- stats::nobs(model)
  correction <- (n_years / (n_years - 1)) * ((n_films - 1) / stats::df.residual(model))
  se <- sqrt(correction * sum(year_scores^2))
  df <- n_years - 1L
  interval <- estimate + c(-1, 1) * stats::qt(0.975, df) * se

  data.frame(
    n_films = n_films,
    n_years = n_years,
    log_budget_elasticity = estimate,
    year_clustered_se = se,
    ci_95_lower = interval[1L],
    ci_95_upper = interval[2L],
    p_one_sided_beta_less_than_one = stats::pt((estimate - 1) / se, df),
    gross_multiplier_for_double_budget = 2^estimate,
    gross_to_budget_multiplier_for_double_budget = 2^(estimate - 1)
  )
}

plot_yearly_comparisons <- function(comparisons, n_films) {
  plot_data <- rbind(
    data.frame(year = comparisons$year, measure = "Median gross-to-budget ratio",
               difference = comparisons$median_ratio_high_minus_low),
    data.frame(year = comparisons$year, measure = "Success rate (percentage points)",
               difference = 100 * comparisons$success_rate_high_minus_low)
  )
  ggplot2::ggplot(plot_data, ggplot2::aes(x = year, y = difference)) +
    ggplot2::geom_hline(yintercept = 0, colour = "#718191", linewidth = 0.4) +
    ggplot2::geom_segment(ggplot2::aes(xend = year, y = 0, yend = difference),
                          linewidth = 0.35, colour = "#8AAAC5") +
    ggplot2::geom_point(size = 1.8, colour = "#21537A") +
    ggplot2::facet_wrap(ggplot2::vars(measure), ncol = 1, scales = "free_y") +
    ggplot2::scale_x_continuous(breaks = seq(1980, 2020, by = 5)) +
    ggplot2::labs(
      title = "How high- and low-budget film returns compare by year",
      subtitle = "High minus low within each catalog year. Values above zero favor high-budget films.",
      x = "Catalog year", y = NULL,
      caption = paste0("Kaggle Movie Industry dataset, 1980–2019. ", format(n_films, big.mark = ","),
                       " eligible films. Success means gross / budget of 2.5 or higher.")
    ) +
    ggplot2::theme_minimal(base_size = 12) +
    ggplot2::theme(
      panel.grid.minor = ggplot2::element_blank(),
      panel.grid.major.x = ggplot2::element_blank(),
      panel.spacing.y = grid::unit(1.2, "lines"),
      strip.text = ggplot2::element_text(face = "bold", hjust = 0),
      plot.title = ggplot2::element_text(face = "bold"),
      plot.caption = ggplot2::element_text(hjust = 0, colour = "#445464"),
      plot.margin = ggplot2::margin(14, 20, 10, 14),
      plot.title.position = "plot"
    )
}

analyze_rq1 <- function(output_dir = file.path("outputs", "rq1")) {
  input <- file.path("data", "processed", "movies_financial.rds")
  if (!file.exists(input)) {
    stop("Run Rscript R/prepare_movies.R from the repository root first.", call. = FALSE)
  }
  movies <- readRDS(input)
  stopifnot(
    all(movies$financial_eligible),
    all(is.finite(movies$budget) & movies$budget > 0),
    all(is.finite(movies$gross) & movies$gross > 0),
    !anyNA(movies[c("year", "budget_tier", "gross_to_budget", "financial_success")]),
    all(table(movies$year, movies$budget_tier) > 0L)
  )
  movies$log_budget <- log(movies$budget)
  movies$log_gross <- log(movies$gross)
  elasticity <- estimate_budget_elasticity(movies)

  yearly_tiers <- movies |>
    dplyr::summarise(
      n_films = dplyr::n(),
      median_gross_to_budget = stats::median(gross_to_budget),
      success_rate = mean(financial_success),
      .by = c(year, budget_tier)
    ) |>
    dplyr::arrange(year, budget_tier)
  tier_summary <- yearly_tiers |>
    dplyr::summarise(
      n_films = sum(n_films),
      n_years = dplyr::n(),
      average_yearly_median_gross_to_budget = mean(median_gross_to_budget),
      average_yearly_success_rate = mean(success_rate),
      .by = budget_tier
    ) |>
    dplyr::arrange(budget_tier)

  high <- dplyr::filter(yearly_tiers, budget_tier == "high")
  low <- dplyr::filter(yearly_tiers, budget_tier == "low")
  comparisons <- dplyr::inner_join(high, low, by = "year", suffix = c("_high", "_low"),
                                   relationship = "one-to-one") |>
    dplyr::transmute(
      year,
      median_ratio_high_minus_low = median_gross_to_budget_high - median_gross_to_budget_low,
      success_rate_high_minus_low = success_rate_high - success_rate_low
    )

  # An exploratory check prompted by the large annual gaps early in the sample.
  later_movies <- dplyr::filter(movies, year >= 1990L)
  later_comparisons <- dplyr::filter(comparisons, year >= 1990L)
  sensitivity <- data.frame(
    sample = c("1980–2019", "1990–2019"),
    rbind(elasticity, estimate_budget_elasticity(later_movies)),
    mean_yearly_median_ratio_high_minus_low = c(
      mean(comparisons$median_ratio_high_minus_low),
      mean(later_comparisons$median_ratio_high_minus_low)
    ),
    mean_yearly_success_rate_high_minus_low = c(
      mean(comparisons$success_rate_high_minus_low),
      mean(later_comparisons$success_rate_high_minus_low)
    )
  )

  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  readr::write_csv(elasticity, file.path(output_dir, "rq1_model.csv"))
  readr::write_csv(tier_summary, file.path(output_dir, "rq1_budget_tiers.csv"))
  readr::write_csv(yearly_tiers, file.path(output_dir, "rq1_yearly_tiers.csv"))
  readr::write_csv(comparisons, file.path(output_dir, "rq1_high_minus_low.csv"))
  readr::write_csv(sensitivity, file.path(output_dir, "rq1_sensitivity.csv"))
  ggplot2::ggsave(file.path(output_dir, "rq1_yearly_returns.png"),
                  plot_yearly_comparisons(comparisons, nrow(movies)),
                  width = 10, height = 6.2, dpi = 200, bg = "white")
  invisible(list(elasticity = elasticity, tiers = tier_summary, comparisons = comparisons,
                 sensitivity = sensitivity))
}

if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  if (length(args) > 1L) {
    stop("Usage: Rscript RQ1/analyze_rq1.R [output_directory]", call. = FALSE)
  }
  if (length(args)) analyze_rq1(args[[1L]]) else analyze_rq1()
}
