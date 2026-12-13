# Full rebuild from the project root:
#   Rscript run_all.R            use the committed incident data
#   Rscript run_all.R --fetch    also pull raw status feeds into data/raw/
run <- function(cmd, args) {
  if (system2(cmd, args) != 0) stop("step failed: ", cmd, " ", paste(args, collapse = " "))
}
if ("--fetch" %in% commandArgs(trailingOnly = TRUE)) run("Rscript", "scripts/fetch_incidents.R")
run("Rscript", "scripts/validate_incidents.R")
run("Rscript", "scripts/build_graph.R")
run("Rscript", "tests/testthat.R")
run("quarto", "render")
run("Rscript", "scripts/update_readme.R")
