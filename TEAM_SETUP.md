# Team setup and daily workflow

## First setup

1. Accept your GitHub invitation. Install [R 4.5.2](https://cran.r-project.org/), [RStudio Desktop](https://posit.co/download/rstudio-desktop/), and [Git](https://git-scm.com/downloads).
2. In RStudio, choose **File → New Project → Version Control → Git**. Use `https://github.com/xsaadahmed/STAT535_Project.git` and sign in if prompted. If you cloned in a terminal, open `STAT535_Project.Rproj` from the clone.
3. Let the project initialize `renv` on your first session. Run `source("R/restore_environment.R")` and then `source("R/validate_setup.R")` in the R console. From a terminal at the repository root, run `Rscript R/restore_environment.R` and `Rscript R/validate_setup.R`. The restore script uses Windows package binaries when R would otherwise consider both source and binary packages.
4. Keep shared paths relative to the project root. The untouched CSV is already available at `data/raw/movies.csv`.

## Analysis ownership

| Teammate | Work |
| --- | --- |
| Saad Ahmed | RQ1 on relative production budgets and financial returns, Monte Carlo simulation and bootstrap analysis, and the GitHub and R environment |
| Mohammed Maklai | RQ2 on genre risk and reward, collection of director birth dates, and final code and data packaging |
| Kashish Jaimin Parekh | RQ3 on predictive modeling, data cleaning and integration, and reproducibility testing and results integration |

## Everyday Git workflow

1. Start from an up-to-date `main` and create a branch for your change. Use RStudio's Git pane or the terminal commands below.
2. Stage the intended files, read the diff, commit, and push the branch. Coordinate edits to shared inputs or scripts with the teammates who use them.
3. Open a pull request into `main` and ask a teammate to review it. GitHub Actions checks the R environment and data pipeline on pushes to `main` and on pull requests. Team review before merging is a shared convention on this private repository under its current GitHub plan.

```sh
git switch main
git pull --ff-only
git switch -c your-name/short-task-name
# After editing, stage the specific files you changed.
git status
git diff --cached
git commit -m "Describe the project change"
git push -u origin HEAD
```

Keep credentials and scratch files local. Generated files under `data/processed/` and `outputs/` are ignored by default. Document how to regenerate anything the team needs from those folders.

Run `Rscript R/prepare_movies.R` after pulling a change to the data pipeline or the director birth-date lookup. Coordinate changes to eligibility, derived variables, and the shared lookup in a pull request so all three analyses use the same definitions. See [data preparation](data/README.md).

## Updating R packages

If your scripts add a package, install it with `renv::install("package-name")` and add it to `Imports` in `DESCRIPTION`. Run `renv::snapshot()`, run the setup check, and include the resulting `renv.lock` change in the pull request. After pulling a changed lockfile, run `source("R/restore_environment.R")` again.
