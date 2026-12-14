# RQ1 draft: Movie budgets and returns

Among 5,425 films from 1980–2019, a film with twice the production budget was estimated to gross 1.91 times as much as films in the same catalog year. Gross per budget dollar was about 4.7% lower. The log-log regression with year fixed effects estimated a budget elasticity of 0.93 (95% CI 0.88–0.99, one-sided p = 0.007 against an elasticity of 1). Standard errors were clustered by year.

High-budget films had the higher median gross-to-budget ratio in 22 of 40 years. With each year weighted equally, the success rates were 43.8% for low-budget films and 37.8% for high-budget films. Success means gross was at least 2.5 times production budget. In an exploratory check using 1990–2019, success rates were nearly identical and the elasticity interval included 1. The sample covers films with reported budgets and gross. The return measure is gross per production dollar, and net profit would also require other costs and revenue information.

See the [year-by-year chart](results/rq1_yearly_returns.png), [budget tier summary](results/rq1_budget_tiers.csv), and [model and sensitivity results](results/rq1_sensitivity.csv). The [data guide](../data/README.md) defines the financial sample and budget tiers.

## Reproduce

From the repository root, restore the R environment and run the two analysis steps.

```sh
Rscript R/restore_environment.R
Rscript R/prepare_movies.R
Rscript RQ1/analyze_rq1.R
```

By default, the script writes to `outputs/rq1/`. Pass `RQ1/results` as the last argument to refresh the committed draft results.
