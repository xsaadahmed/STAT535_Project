analysis_scripts <- c(RQ1 = "analyze_rq1.R", MonteCarlo = "simulate_portfolios.R",
                      Bootstrap = "bootstrap_portfolios.R")

validate_analysis_results <- function() {
  scratch <- tempfile("stat535-results-")
  dir.create(scratch)
  on.exit(unlink(scratch, recursive = TRUE), add = TRUE)

  for (folder in names(analysis_scripts)) {
    script <- file.path(folder, analysis_scripts[[folder]])
    if (!file.exists(script)) next  # The analysis PRs can merge independently.

    generated <- file.path(scratch, folder)
    status <- system2(file.path(R.home("bin"), "Rscript"), shQuote(c(script, generated)))
    if (status != 0L) stop("Analysis failed: ", script)

    committed <- file.path(folder, "results")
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
    if (!length(figures) || !identical(figures, list.files(generated, pattern = "\\.png$"))) {
      stop("Unexpected figures for ", folder)
    }
    png_header <- as.raw(c(137, 80, 78, 71, 13, 10, 26, 10))
    for (figure in figures) {
      if (!identical(readBin(file.path(generated, figure), "raw", n = 8L), png_header)) {
        stop("Invalid PNG: ", folder, "/", figure)
      }
    }
    message("Reproduced ", folder, " tables and figures.")
  }
}

validate_analysis_results()
