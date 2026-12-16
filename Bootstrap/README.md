# Historical bootstrap for five-film portfolios

The Monte Carlo analysis draws five independent films with replacement within one genre and budget tier. Each has the same production budget, so the portfolio's gross-to-budget ratio is the average of its five film ratios. The historical bootstrap repeats that simulation after resampling the original historical films, with replacement and at the original group size. It measures how the estimated median and event probabilities vary with the historical sample.

The main run uses seed 5352026, 2,000 historical resamples per group and 4,000 five-film portfolios per resample. It reports 95% percentile intervals for 24 groups with at least 20 films. The two groups in each direct contrast are independently resampled. The script replays the Monte Carlo point estimates with seed 535 and checks the relevant columns against the committed Monte Carlo table when it is present.

| Portfolio | Median gross / budget | Chance below 1× | Chance of at least 2.5× |
| --- | ---: | ---: | ---: |
| Mid-budget action | 2.12× [1.92, 2.37] | 5.75% [3.65%, 8.85%] | 37.22% [28.52%, 45.68%] |
| Mid-budget horror | 2.91× [2.16, 4.10] | 2.00% [0.38%, 6.60%] | 60.90% [38.22%, 78.90%] |
| High-budget animation | 3.56× [3.18, 4.01] | 0.18% [0.00%, 0.43%] | 82.65% [74.68%, 90.18%] |

The direct horror-minus-action median gap is +0.79×. Its main-run interval is [+0.004×, +1.979×], and a higher-repetition run gives [−0.008×, +2.048×]. The main interval for the below-1× gap is [−7.25, +1.10] percentage points. The estimated advantage at 2.5× has a lower bound near zero and also crosses zero in the higher-repetition run. Mid-budget horror looks promising, with uncertainty about a clear advantage over action.

## Check against the independent review

The review reported approximate median intervals of [2.18×, 4.34×] for horror and [1.91×, 2.36×] for action. The original Monte Carlo point estimates match. The bootstrap resamples film rows before drawing portfolios and uses the same group membership and ratio. To check sensitivity to the random draws, we sorted each group by `movie_id`, set the seed shown for action and one higher for horror, and called `bootstrap_group()` separately for each group with the settings below.

| Action seed | Historical resamples | Portfolios per resample | Horror median interval | Horror minus action median interval |
| ---: | ---: | ---: | ---: | ---: |
| 535 | 2,000 | 4,000 | [2.174, 4.161] | [+0.006, +2.042] |
| 2035 | 2,000 | 4,000 | [2.152, 4.158] | [−0.018, +2.045] |
| 535 | 2,000 | 8,000 | [2.194, 4.200] | [+0.022, +2.090] |
| 5352027 | 8,000 | 6,000 | [2.166, 4.154] | [−0.008, +2.048] |

The horror upper endpoint moves across runs with different seeds and inner simulation sizes. These runs did not reproduce 4.34×, and the review's exact settings were unavailable. The larger run supports an upper endpoint around 4.15× for this implementation. The conclusion uses the direction and uncertainty of the contrast across runs.

## Reproduce

After restoring the R environment, run from the repository root.

```sh
Rscript R/prepare_movies.R
Rscript Bootstrap/bootstrap_portfolios.R Bootstrap/results
```

Without the final argument, the script writes to `outputs/bootstrap/`. See the [interval table](results/portfolio_bootstrap_intervals.csv), [direct contrast](results/portfolio_bootstrap_contrast.csv), and [figure](results/portfolio_bootstrap_intervals.png).
