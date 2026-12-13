# Movie Industry dataset

`raw/movies.csv` is the original CSV from Daniel Grijalva's [Movie Industry dataset on Kaggle](https://www.kaggle.com/datasets/danielgrijalvas/movies), version 2, listed as CC0 (public domain). It contains 7,668 movie records and 15 columns, with values in the `year` column from 1980 through 2020.

The CSV is stored byte-for-byte as downloaded. Its SHA-256 is `addcc5390a8ebca83ff24f8b8de9341ca21ed8572931fd0a055b7c212d21e142`. Use `data/processed/` for derived data and keep the source CSV intact.

## Rebuild the data

Run `Rscript R/prepare_movies.R` from the project root after restoring the R environment. Run `Rscript R/validate_prepared_data.R` to check the source sample and exercise the director join with temporary test data.

| Generated file in `data/processed/` | Contents |
| --- | --- |
| `movies_clean.rds` | All 7,668 records, clean fields, and eligibility flags. Each `movie_id` identifies one row of the pinned source file. |
| `movies_financial.rds` | 5,425 eligible films for downstream analyses. Load with `readRDS("data/processed/movies_financial.rds")`. |
| `missing_financial_data.csv` | Budget and gross availability overall, by catalog year, and by genre. Rates use the records left after the 2020 exclusion. |
| `director_lookup.csv` | Exact director keys, film counts, and an example credit for verifying identity. Sorted by the number of eligible financial films. |

## Cleaning and preprocessing choices

- **Release timing.** `year` preserves Kaggle's catalog year and defines within-year budget comparisons. `listed_release_year`, `release_month`, and `release_quarter` come from `released`, which can describe another market or a later release. The two year fields disagree for 1,324 films. We flag those films and exclude a record from the financial sample if either year is 2020. This excludes 25 catalog-year records and seven additional records with a listed 2020 release. `release_date` stores a full date only when the source gives a day. Month-only or year-only text contributes only the components it supplies.
- **Financial eligibility.** Budget and gross must be finite and positive. We preserve separate validity flags and keep excluded films in the full table. After the 2020 rule, 2,211 of 7,636 records (29.0%) lack usable budget or gross. The audit lets the team compare that rate across years and genres. The source has 2,171 missing budgets and 189 missing gross figures before the year exclusion, with 128 missing both.
- **Financial variables.** `gross_to_budget` divides reported gross by reported production budget. `financial_success` marks a ratio of at least 2.5 as the project's success proxy. Both are missing for excluded films. The CSV supplies no distribution, marketing, or other cost information needed to estimate net profit.
- **Relative budget.** Within each catalog year, rank all positive budgets that pass the 2020 rule, including films with unavailable gross. A film's percentile is `(average rank - 0.5) / number of available budgets`. Low is at or below one third, medium is above one third through two thirds, and high is above two thirds. Identical budgets share a tier. This puts 1,797 financial-sample films in low, 1,801 in medium, and 1,827 in high.
- **Prediction inputs.** The cleaned table retains raw score, votes, gross, and financial outcomes for documentation and analysis. Score, votes, and gross are post-release information. Keep them out of any pre-release predictor set. Release timing comes from the recorded market release and should be treated as a proxy if a planned release date is unavailable.

## Director birth-date handoff

Use the keys in `director_lookup.csv` to prepare `data/external/director_birth_dates.csv` once the director sources have been verified. The join accepts these columns.

| Column | Expected value |
| --- | --- |
| `director` | The exact lookup key, including punctuation and accents. The join collapses whitespace. Include one row per verified director key. Verify identity using film credits and omit ambiguous keys until resolved. |
| `director_birth_date` | A complete verified date in `YYYY-MM-DD` format. Omit entries with only a birth year or month. |
| `birth_date_source` | An HTTPS link to the source used to verify the birth date. |

Rerun the pipeline after adding the lookup. The many-to-one join preserves the film rows and computes `director_age` in completed years on the recorded release date. `director_age_status` explains why an age is missing, including an unavailable birth date, an unavailable release day, or a release recorded before birth. Before the external lookup arrives, the pipeline builds both datasets with director ages missing.
