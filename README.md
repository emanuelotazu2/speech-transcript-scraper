# Speech Transcript Scraper

An R script that collects public speech and hearing transcripts from Rev.com's transcript
library and saves each one as a plain-text file, ready for text analysis.

I wrote it as a **DLA Assistant at the Digital Liberal Arts Lab (DLA), Macalester College**,
during the 2024-25 academic year. Three faculty members asked for a collection of political
speech transcripts to use in a course, and I took care of the technical side: writing and
running the scraper. The transcripts belong to their publisher, so **none are included
here**; this repository contains only the code.

## What it does

1. Reads the transcript library page by page, following the "next page" link until it runs out.
2. Visits each transcript and extracts its text, leaving out the site's copyright notice.
3. Saves one file per transcript (named after its title) and an `index.csv` with titles and URLs.

It pauses between requests so it does not hammer the site.

## Usage

```r
install.packages(c("rvest", "dplyr", "stringr"))
```

```bash
# the first 2 transcripts of page 1, as a quick test
Rscript scripts/scrape_transcripts.R data/transcripts 1 2

# everything (slow, and read the note below first)
Rscript scripts/scrape_transcripts.R data/transcripts
```

Arguments: `OUTPUT_DIR [MAX_PAGES] [MAX_ITEMS]`. Output goes under `data/`, which is git-ignored.

Each text file looks like this (invented example):

```text
Speaker One (00:01):
Good morning, and thank you all for coming.
Speaker Two (00:09):
Thank you. Let me start with the budget.
```

## Please read before running

- Rev.com's transcripts are their content. Check the site's terms of use and `robots.txt`
  before scraping, keep the volume small, and **do not republish the downloaded text**.
- The scraper is for research or teaching use on a small scale, not for building a mirror.

## A scraper is only as stable as the website

I first wrote this against the site's structure in late 2024. Rev.com has since moved and
redesigned its library, so the first version no longer found anything, and I updated the
selectors (the listing grid, the "next page" link and the transcript text blocks) in
December 2026. If it stops working again, inspect the page and adjust `scrape_listing()` and
`scrape_transcript_text()` in `scripts/scrape_transcripts.R`; they are the only places that
depend on the page structure.

## Limits

- No automated tests; I checked it by hand on a couple of pages and on the page-to-page navigation.
- Transcripts without text, or pages that fail to load, are skipped with a message rather than retried.
- File names come from titles, so two transcripts with the same title overwrite each other.

## License

Code released under the [MIT License](LICENSE). The licence does not cover any transcript
downloaded with it.
