compare_results <- function(folder, committed, generated, expect_figures = TRUE) {
  tables <- list.files(committed, pattern = "\\.csv$")
  if (!length(tables) || !identical(tables, list.files(generated, pattern = "\\.csv$"))) {
    stop("Unexpected result tables for ", folder)
  }
  for (table in tables) {
    expected <- readr::read_csv(file.path(committed, table), show_col_types = FALSE)
    actual <- readr::read_csv(file.path(generated, table), show_col_types = FALSE)
    comparison <- all.equal(as.data.frame(actual), as.data.frame(expected), tolerance = 1e-10)
    if (!isTRUE(comparison)) stop(folder, "/", table, ": ", paste(comparison, collapse = ", "))
  }

  # Fonts and graphics devices can produce different PNG bytes on each OS.
  figures <- list.files(committed, pattern = "\\.png$")
  if ((expect_figures && !length(figures)) ||
      !identical(figures, list.files(generated, pattern = "\\.png$"))) {
    stop("Unexpected figures for ", folder)
  }
  png_header <- as.raw(c(137, 80, 78, 71, 13, 10, 26, 10))
  for (figure in figures) {
    if (!identical(readBin(file.path(generated, figure), "raw", n = 8L), png_header)) {
      stop("Invalid PNG: ", folder, "/", figure)
    }
  }
  message("Reproduced ", folder, " tables", if (length(figures)) " and figures", ".")
}

run_analysis_script <- function(script, args = character(), flags = character()) {
  status <- system2(file.path(R.home("bin"), "Rscript"), shQuote(c(flags, script, args)))
  if (status != 0L) stop("Analysis failed: ", script)
}

run_team_analyses <- function(scratch) {
  # RQ2 and RQ3 write to fixed paths. Stage only the inputs they read so their
  # regular command-line entry points can run without overwriting tracked files.
  rq2_script <- file.path("RQ2", "rq2_genre_risk_reward.R")
  rq3_script <- file.path("RQ3", "analyze_rq3.R")
  inputs <- c(rq2_script, rq3_script,
              "R/prepare_movies.R", "R/read_movies.R", "data/raw/movies.csv",
              "data/processed/movies_financial.rds", "data/director_dob.csv")
  for (input in inputs) {
    destination <- file.path(scratch, input)
    dir.create(dirname(destination), recursive = TRUE, showWarnings = FALSE)
    if (!file.copy(input, destination)) stop("Could not stage analysis input: ", input)
  }

  root <- getwd()
  previous <- Sys.getenv("R_LIBS", unset = NA_character_)
  on.exit({
    setwd(root)
    if (is.na(previous)) Sys.unsetenv("R_LIBS") else Sys.setenv(R_LIBS = previous)
  }, add = TRUE)
  # The scratch directory inherits the libraries already restored by renv.
  Sys.setenv(R_LIBS = paste(.libPaths(), collapse = .Platform$path.sep))
  setwd(scratch)
  run_analysis_script(rq2_script, flags = "--vanilla")
  run_analysis_script(rq3_script, flags = "--vanilla")
  compare_results("RQ2", file.path(root, "RQ2"), file.path("outputs", "rq2"))
  compare_results("RQ3", file.path(root, "RQ3", "results"), file.path("RQ3", "results"),
                  expect_figures = FALSE)
}

validate_analysis_results <- function() {
  scratch <- tempfile("stat535-results-")
  dir.create(scratch)
  on.exit(unlink(scratch, recursive = TRUE), add = TRUE)

  analysis_scripts <- c(RQ1 = "analyze_rq1.R", MonteCarlo = "simulate_portfolios.R",
                        Bootstrap = "bootstrap_portfolios.R")
  for (folder in names(analysis_scripts)) {
    script <- file.path(folder, analysis_scripts[[folder]])
    generated <- file.path(scratch, folder)
    run_analysis_script(script, generated)
    compare_results(folder, file.path(folder, "results"), generated)
  }
  run_team_analyses(file.path(scratch, "team"))
}

validate_analysis_results()
