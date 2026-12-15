# Five-film portfolio simulation

Run from the repository root after restoring the R environment.

```sh
Rscript R/prepare_movies.R
Rscript MonteCarlo/simulate_portfolios.R
```

The draft [results table](results/monte_carlo_portfolios.csv) and [downside chart](results/monte_carlo_downside.png) are in `MonteCarlo/results/`. The script writes to `outputs/monte_carlo/` by default. Pass `MonteCarlo/results` as the final argument to refresh the draft files.

Starting with the 5,425-film financial sample, the script independently draws five ratios with replacement from each observed genre and relative budget tier. The five-film average equals total gross divided by total production budget when every film has the same budget. For each of the 43 nonempty groups, it generates 10,000 portfolios with seed 535. It reports the simulated mean, median, standard deviation, probabilities below 1× and at or above 2.5×, and 5th and 10th percentiles. The historical mean is the exact expected portfolio ratio under this sampling model and provides a check on the simulated mean.

The CSV flags groups with fewer than 20 films. This is a descriptive cutoff for the chart, and the full table retains all nonempty groups. There are 24 groups with at least 20 films and 19 sparse groups. Repeated simulation reduces Monte Carlo noise and cannot add historical observations. The results assume historical ratios represent future outcomes and that film outcomes are independent. The ratios do not account for marketing, distribution, or other costs.

## Draft findings

Among mid-budget films, the typical simulated horror portfolio returned 2.91× gross per budget dollar versus 2.12× for action. The probability of falling below 1× was 2.00% for horror and 5.75% for action. High-budget animation had a 3.56× median and 1.90× fifth percentile, with a 0.18% chance of falling below 1×.

Low-budget horror illustrates why the median and downside measures matter. Two films, *Paranormal Activity* and *The Blair Witch Project*, account for 88.5% of the sum of historical ratios in that group. The empirical expected ratio is 110.66× with both films and 12.91× if they are omitted as an outlier diagnostic. The main simulation includes them.
