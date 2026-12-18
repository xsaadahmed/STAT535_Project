# RQ2 genre risk and reward

RQ2 uses the shared financial sample and its within-year budget tiers. The genre summaries include genres with at least 50 films. Tier-level bootstrap intervals require at least 20 films in the cell. The 1× reference means gross equals production budget.

Run from the repository root after restoring the R environment.

```sh
Rscript R/prepare_movies.R
Rscript RQ2/rq2_genre_risk_reward.R
```

The script writes tables and figures to `outputs/rq2/`. The committed results in this folder can be checked with `Rscript R/validate_analysis_results.R`.
