# Scrape public speech and hearing transcripts from Rev.com's transcript library into
# text files.
#
# Usage:
#   Rscript scripts/scrape_transcripts.R OUTPUT_DIR [MAX_PAGES] [MAX_ITEMS]
#
# Writes one .txt file per transcript to OUTPUT_DIR, plus index.csv (title and URL).
# Be a good citizen: the script pauses between requests. Read the site's terms of use
# and robots.txt before running it, and do not republish the downloaded text.
#
# The selectors below match the structure of rev.com/transcripts as of December 2026.
# Websites change; if the script stops finding anything, inspect the page and adjust
# the selectors in `scrape_listing()` and `scrape_transcript_text()`.

library(rvest)
library(dplyr)
library(stringr)

SITE <- "https://www.rev.com"
START_URL <- paste0(SITE, "/transcripts")

# Make a link absolute, keeping links that are already absolute.
absolute_url <- function(href, page_url) {
  if (is.na(href)) return(NA_character_)
  url_absolute(href, page_url)
}

# Transcripts listed on one page, and the link to the next page (NA on the last one).
scrape_listing <- function(page_url) {
  page <- read_html(page_url)

  links <- page |> html_elements(".blog_posts-grid.transcripts a[href^='/transcripts/']")
  hrefs <- html_attr(links, "href")
  texts <- str_squish(html_text(links))

  # Each transcript appears twice (image link and title link); keep the one with a title.
  listing <- data.frame(URL = absolute_url_vec(hrefs, page_url), Title = texts) |>
    filter(Title != "") |>
    distinct(URL, .keep_all = TRUE)

  next_href <- page |> html_element("a.w-pagination-next") |> html_attr("href")
  list(items = listing, next_url = absolute_url(next_href, page_url))
}

absolute_url_vec <- function(hrefs, page_url) vapply(hrefs, absolute_url, character(1), page_url = page_url, USE.NAMES = FALSE)

# Full text of one transcript page. Long transcripts are split across several rich-text
# blocks; the blocks that only hold the copyright disclaimer are left out.
scrape_transcript_text <- function(url) {
  blocks <- read_html(url) |> html_elements(".w-richtext")

  texts <- vapply(blocks, function(block) {
    paragraphs <- block |> html_elements("p") |> html_text(trim = TRUE)
    paste(paragraphs, collapse = "\n")
  }, character(1))

  texts <- texts[nchar(texts) > 0 & !startsWith(texts, "Copyright Disclaimer")]
  if (length(texts) == 0) return(NA_character_)
  paste(texts, collapse = "\n")
}

# "Kamala Harris Speaks at 2024 DNC!" -> "Kamala_Harris_Speaks_at_2024_DNC"
safe_filename <- function(title) {
  title |>
    str_replace_all("[^a-zA-Z0-9\\s]", "") |>
    str_trim() |>
    str_replace_all("\\s+", "_")
}

save_transcript <- function(title, text, output_dir) {
  path <- file.path(output_dir, paste0(safe_filename(title), ".txt"))
  writeLines(text, con = path, useBytes = TRUE)
  path
}

get_all_transcripts <- function(output_dir, max_pages = 50, max_items = Inf, delay = 1) {
  dir.create(output_dir, showWarnings = FALSE, recursive = TRUE)
  collected <- data.frame(URL = character(0), Title = character(0))

  page_url <- START_URL
  for (page_num in seq_len(max_pages)) {
    message("Listing (page ", page_num, "): ", page_url)
    listing <- tryCatch(scrape_listing(page_url), error = function(e) NULL)
    if (is.null(listing) || nrow(listing$items) == 0) break

    items <- listing$items[!listing$items$URL %in% collected$URL, ]
    items <- head(items, max_items - nrow(collected))

    for (i in seq_len(nrow(items))) {
      Sys.sleep(delay)
      text <- tryCatch(scrape_transcript_text(items$URL[i]), error = function(e) NA_character_)
      if (is.na(text)) {
        message("  no text: ", items$Title[i])
        next
      }
      save_transcript(items$Title[i], text, output_dir)
      message("  saved: ", items$Title[i])
    }

    collected <- bind_rows(collected, items)
    if (nrow(collected) >= max_items || is.na(listing$next_url)) break
    page_url <- listing$next_url
    Sys.sleep(delay)
  }

  write.csv(collected, file.path(output_dir, "index.csv"), row.names = FALSE)
  invisible(collected)
}

if (sys.nframe() == 0 && !interactive()) {  # only when run as a script
  args <- commandArgs(trailingOnly = TRUE)
  if (length(args) < 1) stop("Usage: Rscript scripts/scrape_transcripts.R OUTPUT_DIR [MAX_PAGES] [MAX_ITEMS]")
  max_pages <- if (length(args) >= 2) as.integer(args[2]) else 50L
  max_items <- if (length(args) >= 3) as.numeric(args[3]) else Inf
  result <- get_all_transcripts(args[1], max_pages, max_items)
  cat("Done:", nrow(result), "transcripts listed in", file.path(args[1], "index.csv"), "\n")
}
