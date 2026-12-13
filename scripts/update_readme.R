# Writes the README findings from results/summary.json, which the render creates.
s <- jsonlite::read_json("results/summary.json")
m <- function(x) sprintf("€%.2fM", x / 1e6)
signed <- function(x) paste0(if (x < 0) "−" else "+", m(abs(x)))

findings <- c(
  sprintf(
    "- The %d first-tier dependencies form %d failure domains. Base-case annual loss: mean %s, VaR 95 %s, VaR 99 %s.",
    s$first_tier, s$failure_domains, m(s$base$mean), m(s$base$var95), m(s$base$var99)
  ),
  sprintf(
    "- Shared hosting changes VaR 99 by %s against a model that treats each Register entry as independent; assumed correlation changes it by %s.",
    signed(s$structure_effect_var99), signed(s$correlation_effect_var99)
  ),
  sprintf(
    "- Incident handling and regulatory cost make up %.0f%% of losses in the worst 1%% of years.",
    100 * s$regulatory_share_tail
  ),
  sprintf(
    "- The result rests mainly on assumptions: only %d incidents qualify, and moving `%s` across its range takes VaR 99 from %s to %s.",
    s$qualifying_incidents, s$top_sensitivity, m(s$top_sensitivity_low), m(s$top_sensitivity_high)
  )
)

readme <- readLines("README.md")
start <- which(readme == "<!-- findings:start -->")
end <- which(readme == "<!-- findings:end -->")
stopifnot(length(start) == 1, length(end) == 1)
writeLines(c(readme[seq_len(start)], findings, readme[end:length(readme)]), "README.md")
