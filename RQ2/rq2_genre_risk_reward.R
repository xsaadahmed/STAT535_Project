# =============================================================================
# STAT 535 - RQ2: Which genres offer the best balance of risk and reward?
# Author: Mohammed Maklai
#
# Input : data/processed/movies_financial.rds (R/prepare_movies.R)
# Output: outputs/rq2/ (tables as .csv, plots as .png)
#
# Steps
#   1. Load the shared financial sample and its 2020 exclusion
#   2. Use the shared gross-to-budget ratio and success flag, and mark ratios below 1
#   3. Use the shared within-year budget tiers
#   4. Keep genres with at least 50 movies
#   5. Summary stats per genre and per genre x budget category
#   6. Bootstrap 95% CIs (median ratio, success rate, flop rate)
#   7. Kruskal-Wallis test: do genres differ in returns?
#   8. Plots for the slides
# =============================================================================

library(dplyr)
library(readr)
library(tidyr)
library(ggplot2)

set.seed(535)

in_path  <- file.path("data", "processed", "movies_financial.rds")
out_dir  <- file.path("outputs", "rq2")
B        <- 5000      # bootstrap resamples
min_n    <- 50        # minimum movies per genre
min_cell <- 20        # minimum movies per genre x budget cell to report it

dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# ---- 1-4. Use the shared data ------------------------------------------------
if (!file.exists(in_path)) {
  stop("Run Rscript R/prepare_movies.R from the repository root first.", call. = FALSE)
}
movies <- readRDS(in_path)
fin <- movies %>%
  filter(!is.na(genre)) %>%
  mutate(
    ratio     = gross_to_budget,
    log_ratio = log(ratio),
    success   = financial_success,
    flop      = ratio < 1,
    budget_cat = factor(budget_tier, levels = c("low", "medium", "high"),
                        labels = c("Low", "Medium", "High"))
  )

genre_counts <- count(fin, genre, sort = TRUE)
keep_genres  <- genre_counts$genre[genre_counts$n >= min_n]

rq2 <- fin %>% filter(genre %in% keep_genres)

cat("Movies with complete financial data (excl. 2020):", nrow(fin), "\n")
cat("Genres with >=", min_n, "movies:", paste(keep_genres, collapse = ", "), "\n")
cat("Movies used in RQ2:", nrow(rq2), "\n\n")
write_csv(genre_counts, file.path(out_dir, "genre_counts.csv"))

# ---- 5. Summary statistics --------------------------------------------------
summarise_returns <- function(df) {
  df %>% summarise(
    n              = n(),
    median_ratio   = median(ratio),
    mean_log_ratio = mean(log_ratio),
    sd_log_ratio   = sd(log_ratio),       # risk = spread of (log) returns
    success_rate   = mean(success),       # P(ratio >= 2.5)
    flop_rate      = mean(flop),          # P(ratio < 1)
    .groups = "drop"
  )
}

genre_summary <- rq2 %>% group_by(genre) %>% summarise_returns() %>%
  arrange(desc(median_ratio))

cell_summary <- rq2 %>% group_by(genre, budget_cat) %>% summarise_returns() %>%
  mutate(enough_data = n >= min_cell)

# ---- 6. Bootstrap confidence intervals --------------------------------------
# Percentile bootstrap: resample movies within a group B times
boot_ci <- function(x_ratio) {
  n <- length(x_ratio)
  stats <- replicate(B, {
    s <- x_ratio[sample.int(n, n, replace = TRUE)]
    c(median(s), mean(s >= 2.5), mean(s < 1))
  })
  q <- apply(stats, 1, quantile, probs = c(0.025, 0.975))
  tibble(median_lo  = q[1, 1], median_hi  = q[2, 1],
         success_lo = q[1, 2], success_hi = q[2, 2],
         flop_lo    = q[1, 3], flop_hi    = q[2, 3])
}

genre_ci <- rq2 %>% group_by(genre) %>%
  reframe(boot_ci(ratio))
genre_summary <- left_join(genre_summary, genre_ci, by = "genre")

cell_ci <- rq2 %>% group_by(genre, budget_cat) %>%
  filter(n() >= min_cell) %>%
  reframe(boot_ci(ratio))
cell_summary <- left_join(cell_summary, cell_ci, by = c("genre", "budget_cat"))

write_csv(genre_summary, file.path(out_dir, "genre_summary.csv"))
write_csv(cell_summary,  file.path(out_dir, "genre_by_budget_summary.csv"))

cat("===== Genre summary (sorted by median ratio) =====\n")
print(genre_summary %>%
        transmute(genre, n,
                  median = round(median_ratio, 2),
                  median_CI = sprintf("[%.2f, %.2f]", median_lo, median_hi),
                  risk_sd = round(sd_log_ratio, 2),
                  success = sprintf("%.0f%% [%.0f, %.0f]", 100*success_rate,
                                    100*success_lo, 100*success_hi),
                  flop = sprintf("%.0f%% [%.0f, %.0f]", 100*flop_rate,
                                 100*flop_lo, 100*flop_hi)),
      n = Inf, width = Inf)

# ---- 7. Hypothesis test -----------------------------------------------------
# H0: log gross-to-budget ratio has the same distribution in every genre
kw <- kruskal.test(log_ratio ~ genre, data = rq2)
cat("\nKruskal-Wallis test across genres: chi-sq =", round(kw$statistic, 2),
    ", df =", kw$parameter, ", p-value =", signif(kw$p.value, 3), "\n")

# Same test within each budget category (is the genre effect there at
# comparable budgets?)
kw_by_budget <- rq2 %>% group_by(budget_cat) %>%
  summarise(p_value = kruskal.test(log_ratio ~ genre)$p.value, n = n(),
            .groups = "drop")
print(kw_by_budget)
write_csv(kw_by_budget, file.path(out_dir, "kruskal_by_budget.csv"))

# ---- 8. Plots ---------------------------------------------------------------
genre_order <- genre_summary$genre   # sorted by median ratio
rq2$genre <- factor(rq2$genre, levels = rev(genre_order))
theme_set(theme_minimal(base_size = 13))

# (a) Distribution of returns by genre
p1 <- ggplot(rq2, aes(x = ratio, y = genre)) +
  geom_boxplot(outlier.alpha = 0.25, fill = "#9ecae1") +
  geom_vline(xintercept = c(1, 2.5), linetype = "dashed",
             colour = c("#d7301f", "#238b45")) +
  scale_x_log10(breaks = c(0.01, 0.1, 1, 2.5, 10, 100),
                labels = c("0.01", "0.1", "1", "2.5", "10", "100")) +
  labs(title = "Gross-to-budget ratio by genre",
       subtitle = "Red marks 1× (gross equals production budget). Green marks the 2.5× success threshold.",
       x = "Gross-to-budget ratio (log scale)", y = NULL)
ggsave(file.path(out_dir, "1_ratio_by_genre_boxplot.png"), p1,
       width = 9, height = 5.5, dpi = 200, bg = "white")

# (b) Risk vs reward
p2 <- ggplot(genre_summary,
             aes(x = sd_log_ratio, y = median_ratio, size = n)) +
  geom_point(colour = "#3182bd", alpha = 0.8) +
  geom_text(aes(label = genre), size = 4, vjust = -1.1, show.legend = FALSE) +
  scale_size(range = c(3, 10), name = "Movies") +
  scale_y_continuous(expand = expansion(mult = 0.15)) +
  scale_x_continuous(expand = expansion(mult = 0.15)) +
  labs(title = "Risk vs reward by genre",
       subtitle = "Top-left = higher return with lower risk",
       x = "Risk: SD of log gross-to-budget ratio",
       y = "Reward: median gross-to-budget ratio")
ggsave(file.path(out_dir, "2_risk_vs_reward.png"), p2,
       width = 8, height = 6, dpi = 200, bg = "white")

# (c) Success and flop rates with bootstrap CIs
rates_long <- genre_summary %>%
  select(genre, success_rate, success_lo, success_hi,
         flop_rate, flop_lo, flop_hi) %>%
  pivot_longer(-genre, names_to = c("measure", ".value"),
               names_pattern = "(success|flop)_(rate|lo|hi)") %>%
  mutate(measure = recode(measure, success = "Success (>= 2.5x)",
                          flop = "Flop (< 1x)"),
         genre = factor(genre, levels = rev(genre_order)))

p3 <- ggplot(rates_long, aes(x = rate, y = genre, colour = measure)) +
  geom_pointrange(aes(xmin = lo, xmax = hi),
                  position = position_dodge(width = 0.5)) +
  scale_x_continuous(labels = scales::percent) +
  scale_colour_manual(values = c("Success (>= 2.5x)" = "#238b45",
                                 "Flop (< 1x)" = "#d7301f")) +
  labs(title = "Probability of success and of flopping, by genre",
       subtitle = "Points = observed rate; bars = 95% bootstrap CI",
       x = "Share of movies", y = NULL, colour = NULL) +
  theme(legend.position = "top")
ggsave(file.path(out_dir, "3_success_flop_rates_ci.png"), p3,
       width = 9, height = 5.5, dpi = 200, bg = "white")

# (d) Success rate within comparable budgets
p4 <- cell_summary %>%
  filter(enough_data) %>%
  mutate(genre = factor(genre, levels = rev(genre_order))) %>%
  ggplot(aes(x = budget_cat, y = genre, fill = success_rate)) +
  geom_tile(colour = "white") +
  geom_text(aes(label = sprintf("%.0f%%\n(n=%d)", 100 * success_rate, n)),
            size = 3.3) +
  scale_fill_gradient(low = "#f7fbff", high = "#238b45",
                      labels = scales::percent, name = "Success rate") +
  labs(title = "Success rate by genre within budget category",
       subtitle = paste0("Budget category relative to same release year; cells with < ",
                         min_cell, " movies hidden"),
       x = "Budget category", y = NULL)
ggsave(file.path(out_dir, "4_success_by_genre_budget.png"), p4,
       width = 8, height = 5.5, dpi = 200, bg = "white")

cat("\nDone. Tables and plots saved in", out_dir, "\n")
