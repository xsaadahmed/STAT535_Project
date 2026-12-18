# Estimate how portfolio summaries change when the historical films are resampled.
# Each inner simulation draws five equal-budget films from one genre and tier.
portfolio_metrics <- function(ratios, portfolios) {
  draws <- sample.int(length(ratios), 5L * portfolios, replace = TRUE)
  values <- colMeans(matrix(ratios[draws], nrow = 5L))
  c(median_ratio = stats::median(values), below_1x = mean(values < 1),
    at_least_2_5x = mean(values >= 2.5))
}

bootstrap_group <- function(ratios, replicates, portfolios) {
  # The outer draw represents uncertainty in the available historical films.
  draws <- replicate(replicates, {
    history <- ratios[sample.int(length(ratios), replace = TRUE)]
    portfolio_metrics(history, portfolios)
  })
  t(draws)
}

summarize_intervals <- function(draws) {
  bounds <- apply(draws, 2L, stats::quantile, probs = c(0.025, 0.975))
  data.frame(metric = colnames(draws), lower_95 = bounds[1L, ], upper_95 = bounds[2L, ],
             row.names = NULL)
}

plot_bootstrap_intervals <- function(intervals) {
  keep <- (intervals$budget_tier == "medium" & intervals$genre %in% c("Action", "Horror")) |
    (intervals$budget_tier == "high" & intervals$genre == "Animation")
  figure <- intervals[keep, ]
  figure$portfolio <- factor(paste(figure$genre, figure$budget_tier, sep = " / "),
                             levels = c("Action / medium", "Horror / medium", "Animation / high"))
  is_probability <- figure$metric != "median_ratio"
  figure[is_probability, c("point_estimate", "lower_95", "upper_95")] <-
    100 * figure[is_probability, c("point_estimate", "lower_95", "upper_95")]
  metric_labels <- c(median_ratio = "Median gross / budget (×)", below_1x = "Chance below 1× (%)",
                     at_least_2_5x = "Chance of 2.5× or more (%)")
  figure$measure <- factor(unname(metric_labels[figure$metric]), levels = unname(metric_labels))
  ggplot2::ggplot(figure, ggplot2::aes(y = portfolio, x = point_estimate)) +
    ggplot2::geom_segment(ggplot2::aes(x = lower_95, xend = upper_95, yend = portfolio),
                          colour = "#3A7897", linewidth = 1.2) +
    ggplot2::geom_point(colour = "#173F59", size = 2.8) +
    ggplot2::facet_wrap(ggplot2::vars(measure), scales = "free_x", nrow = 1) +
    ggplot2::labs(title = "How uncertain are the five-film portfolio estimates?",
                  subtitle = "Dots are the Monte Carlo estimates. Lines show 95% historical-bootstrap intervals.",
                  x = NULL, y = NULL) +
    ggplot2::theme_minimal(base_size = 13) +
    ggplot2::theme(panel.grid.minor = ggplot2::element_blank(),
                   panel.spacing.x = grid::unit(1.25, "lines"),
                   plot.title = ggplot2::element_text(face = "bold"),
                   strip.text = ggplot2::element_text(face = "bold"))
}

run_bootstrap <- function(output_dir = file.path("outputs", "bootstrap")) {
  movies <- readRDS(file.path("data", "processed", "movies_financial.rds"))
  groups <- movies |>
    dplyr::arrange(genre, budget_tier, movie_id) |>
    dplyr::summarise(ratios = list(gross_to_budget), .by = c(genre, budget_tier))
  counts <- lengths(groups$ratios)
  stopifnot(!anyNA(groups[c("genre", "budget_tier")]), all(unlist(groups$ratios) > 0))

  # Replay the committed point estimates, including the RNG draws for small groups.
  set.seed(535L, kind = "Mersenne-Twister", sample.kind = "Rejection")
  points <- lapply(groups$ratios, portfolio_metrics, portfolios = 10000L)
  selected <- which(counts >= 20L)
  replicates <- 2000L
  portfolios <- 4000L
  set.seed(5352026L, kind = "Mersenne-Twister", sample.kind = "Rejection")
  draws <- lapply(groups$ratios[selected], bootstrap_group,
                  replicates = replicates, portfolios = portfolios)
  intervals <- dplyr::bind_rows(lapply(seq_along(selected), function(position) {
    index <- selected[position]
    cbind(genre = groups$genre[index], budget_tier = groups$budget_tier[index],
          historical_films = counts[index], bootstrap_replicates = replicates,
          portfolios_per_replicate = portfolios, point_estimate = unname(points[[index]]),
          summarize_intervals(draws[[position]]))
  }))

  # Compare the genres directly using independent historical draws from each group.
  medium <- groups[selected, ]$budget_tier == "medium"
  horror <- which(medium & groups[selected, ]$genre == "Horror")
  action <- which(medium & groups[selected, ]$genre == "Action")
  contrast <- cbind(comparison = "Mid-budget horror minus mid-budget action",
                    point_estimate = unname(points[[selected[horror]]] - points[[selected[action]]]),
                    summarize_intervals(draws[[horror]] - draws[[action]]))

  # Verify the replayed point estimates against the Monte Carlo table when available.
  saved_path <- file.path("MonteCarlo", "results", "monte_carlo_portfolios.csv")
  if (file.exists(saved_path)) {
    saved <- readr::read_csv(saved_path, show_col_types = FALSE)
    matched <- match(paste(groups$genre, groups$budget_tier), paste(saved$genre, saved$budget_tier))
    columns <- c("simulated_median_ratio", "probability_below_1x", "probability_at_least_2_5x")
    stopifnot(!anyNA(matched), isTRUE(all.equal(do.call(rbind, lapply(points, unname)),
                   unname(as.matrix(saved[matched, columns])), tolerance = 1e-12)))
  }

  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  readr::write_csv(intervals, file.path(output_dir, "portfolio_bootstrap_intervals.csv"))
  readr::write_csv(contrast, file.path(output_dir, "portfolio_bootstrap_contrast.csv"))
  ggplot2::ggsave(file.path(output_dir, "portfolio_bootstrap_intervals.png"),
                  plot_bootstrap_intervals(intervals), width = 11, height = 4.2, dpi = 200, bg = "white")
  invisible(list(intervals = intervals, contrast = contrast))
}

if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  if (length(args) > 1L) stop("Usage: Rscript Bootstrap/bootstrap_portfolios.R [output_directory]", call. = FALSE)
  if (length(args)) run_bootstrap(args[[1L]]) else run_bootstrap()
}
