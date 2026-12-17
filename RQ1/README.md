# RQ1: Modest, borderline evidence of diminishing returns

The full sample provides **modest evidence of diminishing returns**, and the sensitivity checks make the conclusion borderline. Among 5,425 films from 1980–2019, twice the production budget was associated with 1.91 times the gross within the same catalog year. The log-log regression with year fixed effects estimated a budget elasticity of 0.930 (year-clustered CR1 SE 0.027, 95% CI 0.875–0.985, one-sided p = 0.0072 for an elasticity below 1). The 1990–2019 estimate was 0.959 (95% CI 0.903–1.015, p = 0.072). Keeping ratios from 0.01× through 100× gave 0.955 (5,384 films, SE 0.025, 95% CI 0.905–1.005, p = 0.038). The last two intervals are two-sided and both include 1.

| Within-year budget tier | Year-weighted median ratio | Pooled median ratio | Year-weighted success | Pooled success |
| --- | ---: | ---: | ---: | ---: |
| Low | 2.216× | 1.972× | 43.8% | 42.8% |
| Medium | 1.686× | 1.625× | 34.8% | 34.5% |
| High | 1.896× | 1.980× | 37.8% | 39.2% |

Year weighting averages annual medians and annual success rates. Pooling weights films equally. High-budget films had the higher median in 22 of 40 years, and the 1980s cells drove the negative year-weighted gap. In 1990–2019 the high-minus-low gap averaged +0.097× for the median and +0.15 percentage points for success. Medium-budget films ranked lowest on all four summaries, so the pattern is nonmonotonic. Success means gross was at least 2.5 times production budget.

| High minus low | Estimate | 95% year-block bootstrap interval |
| --- | ---: | ---: |
| Year-weighted median ratio | −0.320× | [−0.690×, +0.007×] |
| Pooled median ratio | +0.008× | [−0.223×, +0.293×] |
| Year-weighted success rate | −5.97 pp | [−11.17, −1.14] pp |
| Pooled success rate | −3.55 pp | [−7.78, +0.10] pp |

The bootstrap draws 40 whole years with replacement 5,000 times and keeps the original tiers. This retains the high and low films together within each sampled year. The return ratio and tier share the budget denominator. For comparable grosses, lower budgets mechanically produce larger ratios, so tier comparisons can favor the lower-budget group. Gross per production dollar leaves out other costs and revenue streams needed to calculate profit.

About 29% of records remaining after the 2020 exclusion lack usable budget or gross. The usable share rose from 54.2% in the 1980s to 82.6% in the 2000s and was 57.5% for drama. This uneven coverage can affect comparisons. See the [generated missingness audit](../data/processed/missing_financial_data.csv) after running preparation from the project root, or the [data guide](../data/README.md) in GitHub.

See the [year-by-year chart](results/rq1_yearly_returns.png), [budget tier summary](results/rq1_budget_tiers.csv), [model sensitivities](results/rq1_sensitivity.csv), and [year-block results](results/rq1_year_block_bootstrap.csv).

## Reproduce

Run these three commands from the repository root to restore the R environment, prepare the data, and reproduce RQ1.

```sh
Rscript R/restore_environment.R
Rscript R/prepare_movies.R
Rscript RQ1/analyze_rq1.R
```

By default, the script writes to `outputs/rq1/`. Pass `RQ1/results` as the last argument to refresh the committed draft results.
