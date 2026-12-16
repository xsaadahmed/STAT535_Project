# Five-film portfolio simulation

Run from the repository root after restoring the R environment.

```sh
Rscript R/prepare_movies.R
Rscript MonteCarlo/simulate_portfolios.R
```

The draft [results table](results/monte_carlo_portfolios.csv) and [downside chart](results/monte_carlo_downside.png) are in `MonteCarlo/results/`. The script writes to `outputs/monte_carlo/` by default. Pass `MonteCarlo/results` as the final argument to refresh the draft files.

Starting with the 5,425-film financial sample, the script independently draws five ratios with replacement from each observed genre and relative budget tier. The portfolio return is the average of the five ratios because every film has the same production budget. For each of the 43 nonempty groups, it generates 10,000 portfolios with seed 535. The table reports the median, probabilities below 1× and at or above 2.5×, and the 5th and 10th percentiles for every group. If a group contains any historical ratio below 0.01× or above 100×, the CSV flags it and suppresses its means and standard deviation. Those films remain eligible for the draws. For other groups, the historical mean is the exact expected portfolio ratio and provides a check on the simulated mean.

The CSV flags groups with fewer than 20 films. This is a descriptive cutoff for the chart, and the full table retains all nonempty groups. There are 24 groups with at least 20 films and 19 sparse groups. Repeated simulation reduces Monte Carlo noise and cannot add historical observations. The results assume historical ratios represent future outcomes and that film outcomes are independent. The ratios do not account for marketing, distribution, or other costs.

## Draft findings

The simulated mid-budget median was 2.91× for horror (95% historical-bootstrap interval 2.16×–4.10×) and 2.12× for action (1.92×–2.37×). The estimated chance of falling below 1× was 2.00% for horror and 5.75% for action. The bootstrap difference in downside probabilities included zero, and the direct median difference crossed zero in a higher-repetition check. Horror had the better point estimates, with uncertainty about the size and direction of its advantage. High-budget animation had a 3.56× median (3.18×–4.01×), a 1.90× fifth percentile, and a 0.18% chance of falling below 1×.

Low-budget horror had a 9.04× median and a 2.34× fifth percentile. *Paranormal Activity* and *The Blair Witch Project* account for 88.5% of the sum of historical ratios in that group. The primary simulation retains both films and the results suppress the mean for this group.
