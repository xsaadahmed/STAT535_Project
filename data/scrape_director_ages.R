# =============================================================================
# STAT 535 - Scrape directors' dates of birth and compute age at release
# Author: Mohammed Maklai
#
# Source 1: Wikipedia infobox (rvest)
# Source 2: Wikidata SPARQL
#
# Input : movies.csv (Kaggle Movie Industry dataset)
# Output: data/director_dob.csv              one row per director
#         data/movies_with_director_age.csv  original data + director_age

library(rvest)
library(httr)
library(jsonlite)
library(dplyr)
library(stringr)
library(lubridate)
library(readr)

# ---- Settings ---------------------------------------------------------------
movies_path <- "data/raw/movies.csv"                 
cache_path  <- "data/director_dob.csv"
out_path    <- "data/movies_with_director_age.csv"
pause_sec   <- 0.5                          # be polite to Wikipedia/Wikidata
ua <- user_agent("STAT535 class project (student use; contact: mmaklai@umass.edu)")

dir.create("data", showWarnings = FALSE)

# ---- Load data --------------------------------------------------------------
movies <- read_csv(movies_path, show_col_types = FALSE)
directors <- movies %>%
  filter(!is.na(director), director != "") %>%
  distinct(director) %>%
  pull(director)

cat("Unique directors:", length(directors), "\n")

# ---- Helper: scrape one Wikipedia page --------------------------------------
# Returns a list(dob, precision, url) or NULL if the page is not usable.
scrape_wikipedia_page <- function(title) {
  url <- paste0("https://en.wikipedia.org/wiki/",
                URLencode(gsub(" ", "_", title), reserved = TRUE))
  resp <- tryCatch(GET(url, ua, timeout(15)), error = function(e) NULL)
  if (is.null(resp) || status_code(resp) != 200) return(NULL)

  page <- read_html(content(resp, as = "text", encoding = "UTF-8"))

  # Skip disambiguation pages ("John Smith may refer to ...")
  if (length(html_elements(page, "#disambigbox, .dmbox-disambig")) > 0) return(NULL)

  # Make sure this person is actually a director/filmmaker
  intro <- page %>%
    html_elements(".mw-parser-output p") %>%
    html_text2() %>%
    str_subset("\\S") %>%
    head(2) %>%
    paste(collapse = " ")
  if (!str_detect(tolower(intro), "director|filmmaker|screenwriter|film-maker")) return(NULL)

  # Best case: infobox has a machine-readable birth date <span class="bday">YYYY-MM-DD</span>
  bday <- page %>% html_element(".infobox .bday") %>% html_text2()
  if (!is.na(bday) && str_detect(bday, "^\\d{4}-\\d{2}-\\d{2}$")) {
    return(list(dob = as.Date(bday), precision = "day", url = url))
  }

  # Fallback: pull a birth year out of the "Born" row of the infobox
  born_row <- page %>%
    html_elements(".infobox tr") %>%
    keep(function(.x) str_detect(html_text2(html_element(.x, "th")) %||% "", "^Born"))
  if (length(born_row) > 0) {
    yr <- str_extract(html_text2(born_row[[1]]), "\\b(18[5-9]\\d|19\\d{2}|20[0-1]\\d)\\b")
    if (!is.na(yr)) {
      return(list(dob = as.Date(paste0(yr, "-07-01")), precision = "year", url = url))
    }
  }
  NULL
}

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0 || is.na(a)) b else a
keep <- function(x, f) x[vapply(x, f, logical(1))]

# Try "Name (director)", "Name (filmmaker)", then plain "Name"
scrape_wikipedia <- function(name) {
  for (title in c(paste(name, "(director)"), paste(name, "(filmmaker)"), name)) {
    res <- scrape_wikipedia_page(title)
    Sys.sleep(pause_sec)
    if (!is.null(res)) return(res)
  }
  NULL
}

# ---- Helper: Wikidata fallback ----------------------------------------------
# Looks for a person with this exact English label whose occupation is
# film director / director / filmmaker / screenwriter, and returns their DOB.
# If two different people match with different DOBs, we return NULL (ambiguous).
scrape_wikidata <- function(name) {
  safe_name <- str_replace_all(name, '"', '\\\\"')
  query <- sprintf('
    SELECT DISTINCT ?person ?dob WHERE {
      ?person rdfs:label "%s"@en ;
              wdt:P31 wd:Q5 ;
              wdt:P106 ?occ ;
              wdt:P569 ?dob .
      VALUES ?occ { wd:Q2526255 wd:Q3455803 wd:Q1414443 wd:Q28389 }
    } LIMIT 10', safe_name)

  resp <- tryCatch(
    GET("https://query.wikidata.org/sparql",
        query = list(query = query, format = "json"), ua, timeout(30)),
    error = function(e) NULL)
  Sys.sleep(pause_sec)
  if (is.null(resp) || status_code(resp) != 200) return(NULL)

  rows <- fromJSON(content(resp, as = "text", encoding = "UTF-8"))$results$bindings
  if (length(rows) == 0 || nrow(rows) == 0) return(NULL)

  dobs <- unique(as.Date(substr(rows$dob$value, 1, 10)))
  people <- unique(rows$person$value)
  if (length(people) > 1 && length(dobs) > 1) return(NULL)   # ambiguous

  list(dob = dobs[1], precision = "day", url = people[1])
}

# ---- Main loop (with caching) -----------------------------------------------
if (file.exists(cache_path)) {
  cache <- read_csv(cache_path, show_col_types = FALSE,
                    col_types = cols(dob = col_date(), .default = col_character()))
} else {
  cache <- tibble(director = character(), dob = as.Date(character()),
                  precision = character(), source = character(), url = character())
}

todo <- setdiff(directors, cache$director)
cat("Already done:", nrow(cache), " | Remaining:", length(todo), "\n")

for (i in seq_along(todo)) {
  name <- todo[i]
  res <- tryCatch(scrape_wikipedia(name), error = function(e) NULL)
  src <- "wikipedia"
  if (is.null(res)) {
    res <- tryCatch(scrape_wikidata(name), error = function(e) NULL)
    src <- "wikidata"
  }
  if (is.null(res)) {
    res <- list(dob = as.Date(NA), precision = NA, url = NA)
    src <- "not_found"
  }

  cache <- bind_rows(cache, tibble(director = name, dob = res$dob,
                                   precision = res$precision, source = src,
                                   url = res$url))

  # Save every 25 directors so progress is never lost
  if (i %% 25 == 0 || i == length(todo)) {
    write_csv(cache, cache_path)
    cat(sprintf("[%d/%d] saved. Found so far: %.1f%%\n", i, length(todo),
                100 * mean(cache$source != "not_found")))
  }
}

# ---- Compute age at release -------------------------------------------------
# "released" looks like "June 13, 1980 (United States)"; sometimes only
# "June 1980 (...)" or "1980 (...)". Strip the country, then parse.
movies_age <- movies %>%
  mutate(
    release_str  = str_trim(str_remove(released, "\\s*\\(.*\\)$")),
    release_date = as.Date(parse_date_time(release_str, orders = c("mdy", "my", "y"),
                                           quiet = TRUE)),
    # If the release date can't be parsed, use mid-year of the "year" column
    release_date = coalesce(release_date, as.Date(paste0(year, "-07-01")))
  ) %>%
  left_join(cache %>% select(director, director_dob = dob,
                             dob_precision = precision, dob_source = source),
            by = "director") %>%
  mutate(
    director_age = floor(time_length(interval(director_dob, release_date), "years")),
    # Sanity check: ages outside 15-95 are almost certainly a wrong match
    director_age = if_else(director_age < 15 | director_age > 95, NA_real_, director_age)
  ) %>%
  select(-release_str)

write_csv(movies_age, out_path)

# ---- Summary ----------------------------------------------------------------
cat("\n===== Summary =====\n")
print(count(cache, source))
cat("Movies with director age:", sum(!is.na(movies_age$director_age)), "of",
    nrow(movies_age), sprintf("(%.1f%%)\n", 100 * mean(!is.na(movies_age$director_age))))
cat("Director age at release:\n")
print(summary(movies_age$director_age))
