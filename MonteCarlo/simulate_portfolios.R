# Simulate equal-budget film portfolios separately for each genre and budget tier.
# Run from the repository root after R/prepare_movies.R builds the financial sample.
simulate_group <- function(ratios, portfolios = 10000L, films = 5L) {
  # Each column holds a portfolio drawn with replacement. Equal budgets make
  # the portfolio gross-to-budget ratio the arithmetic mean of its film ratios.
  index <- sample.int(length(ratios), size = portfolios * films, replace = TRUE)
  portfolio_ratios <- colMeans(matrix(ratios[index], nrow = films))
  lower_percentiles <- stats::quantile(portfolio_ratios, c(0.05, 0.10), names = FALSE)
  extreme_history <- any(ratios < 0.01 | ratios > 100)

  # Keep every draw for medians and probabilities. Suppress mean and SD summaries
  # when the group's historical ratios include an extreme value.
  data.frame(
    historical_films = length(ratios),
    extreme_history = extreme_history,
    empirical_expected_ratio = if (extreme_history) NA_real_ else mean(ratios),
    simulated_mean_ratio = if (extreme_history) NA_real_ else mean(portfolio_ratios),
    simulated_median_ratio = stats::median(portfolio_ratios),
    simulated_sd_ratio = if (extreme_history) NA_real_ else stats::sd(portfolio_ratios),
    probability_below_1x = mean(portfolio_ratios < 1),
    probability_at_least_2_5x = mean(portfolio_ratios >= 2.5),
    p05_ratio = lower_percentiles[1L],
    p10_ratio = lower_percentiles[2L]
  )
}

plot_portfolios <- function(results) {
  # Keep sparse groups in the output table, but omit them from the comparison plot.
  displayed <- dplyr::filter(results, !sparse_history)
  ggplot2::ggplot(displayed, ggplot2::aes(y = genre)) +
    ggplot2::geom_vline(xintercept = 1, linetype = "dashed", colour = "#78838E") +
    ggplot2::geom_segment(ggplot2::aes(x = p05_ratio, xend = simulated_median_ratio,
                                      yend = genre), colour = "#80A2B9", linewidth = 0.9) +
    ggplot2::geom_point(ggplot2::aes(x = p05_ratio), colour = "#1C5278", shape = 1, size = 2.2) +
    ggplot2::geom_point(ggplot2::aes(x = simulated_median_ratio), colour = "#1C5278", size = 2.2) +
    ggplot2::facet_wrap(ggplot2::vars(budget_tier), nrow = 1,
                        labeller = ggplot2::as_labeller(c(low = "Low budget", medium = "Medium budget",
                                                        high = "High budget"))) +
    ggplot2::labs(
      title = "Five-film portfolio returns and downside by genre",
      subtitle = "Open dot is the 5th percentile. Filled dot is the median. Dashed line marks 1× gross to budget.",
      x = "Portfolio gross-to-budget ratio", y = NULL,
      caption = "10,000 portfolios per group. Chart shows groups with at least 20 historical films."
    ) +
    ggplot2::theme_minimal(base_size = 12) +
    ggplot2::theme(
      panel.grid.minor = ggplot2::element_blank(),
      panel.spacing.x = grid::unit(1.1, "lines"),
      strip.text = ggplot2::element_text(face = "bold"),
      plot.title = ggplot2::element_text(face = "bold"),
      plot.caption = ggplot2::element_text(hjust = 0),
      plot.margin = ggplot2::margin(14, 15, 10, 14),
      plot.title.position = "plot"
    )
}

run_portfolios <- function(output_dir = file.path("outputs", "monte_carlo")) {
  input <- file.path("data", "processed", "movies_financial.rds")
  if (!file.exists(input)) {
    stop("Run Rscript R/prepare_movies.R from the repository root first.", call. = FALSE)
  }
  movies <- readRDS(input)
  stopifnot(nrow(movies) > 0L, all(movies$financial_eligible),
            all(is.finite(movies$gross_to_budget) & movies$gross_to_budget > 0),
            !anyNA(movies[c("genre", "budget_tier")]))

  # A fixed seed and stable input order reproduce the committed simulation.
  set.seed(535L, kind = "Mersenne-Twister", sample.kind = "Rejection")
  portfolios <- 10000L
  films <- 5L
  minimum_history <- 20L
  results <- movies |>
    dplyr::arrange(genre, budget_tier, movie_id) |>
    dplyr::reframe(simulate_group(gross_to_budget, portfolios, films), .by = c(genre, budget_tier)) |>
    dplyr::mutate(sparse_history = historical_films < minimum_history,
                  films_per_portfolio = films, simulated_portfolios = portfolios,
                  .after = historical_films) |>
    dplyr::arrange(budget_tier, genre)

  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  readr::write_csv(results, file.path(output_dir, "monte_carlo_portfolios.csv"))
  ggplot2::ggsave(file.path(output_dir, "monte_carlo_downside.png"), plot_portfolios(results),
                  width = 11, height = 5.5, dpi = 200, bg = "white")
  invisible(results)
}

if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  if (length(args) > 1L) {
    stop("Usage: Rscript MonteCarlo/simulate_portfolios.R [output_directory]", call. = FALSE)
  }
  if (length(args)) run_portfolios(args[[1L]]) else run_portfolios()
}
