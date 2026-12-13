# Data gate: checks the incident CSVs and parameters before the graph is built
# and the document rendered. Exits with status 1 on any FAIL.
# Run from the project root: Rscript scripts/validate_incidents.R

source("R/model.R")

required <- c(
  "provider", "incident_id", "start_ts", "end_ts", "duration_hours", "severity_tier",
  "affected_region", "affected_service", "source_url", "data_tier",
  "region_in_scope", "source_verified", "include_in_calibration", "verification_note"
)
fails <- character(0)
fail <- function(...) fails <<- c(fails, paste0(...))

for (slug in INCIDENT_PROVIDERS) {
  path <- file.path("data", paste0(slug, "_incidents.csv"))
  if (!file.exists(path)) {
    fail(path, ": file missing")
    next
  }
  df <- read_incidents(slug)
  missing <- setdiff(required, names(df))
  if (length(missing)) {
    fail(slug, ": missing columns ", toString(missing))
    next
  }
  if (nrow(df) == 0) next
  if (anyNA(as.Date(substr(df$start_ts, 1, 10)))) fail(slug, ": unreadable start_ts")
  if (any(df$duration_hours < 0, na.rm = TRUE)) fail(slug, ": negative duration")
  if (!all(df$severity_tier %in% c("full_outage", "partial_outage", "degraded"))) {
    fail(slug, ": unknown severity_tier")
  }
  if (!identical(df$include_in_calibration, qualifies(df))) {
    fail(slug, ": include_in_calibration disagrees with the inclusion rule")
  }
  if (any(df$include_in_calibration & is.na(df$duration_hours))) {
    fail(slug, ": included row without a duration")
  }
}

if (!length(fails)) {
  params <- load_parameters()
  stats <- incident_stats(as_of_date(params))
  print(as.data.frame(stats), digits = 3, row.names = FALSE)
  message("Window: 36 months before ", as_of_date(params), ". Intervals are exact Poisson 95%.")
}

if (length(fails)) {
  message(paste("FAIL:", fails, collapse = "\n"))
  quit(status = 1)
}
message("PASS")
