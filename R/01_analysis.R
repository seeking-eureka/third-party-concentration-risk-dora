# Simulations and derived results used in the text. Source after R/00_setup.R.
with_par <- function(...) {
  q <- p
  changes <- c(...)
  q[names(changes)] <- changes
  q
}
independent <- with_par(COPULA_THETA = 0, COPULA_THETA_SETTLEMENT = 0)

base <- simulate(p, edges)
aware0 <- simulate(independent, edges)
naive <- simulate(independent, edges, register_naive = TRUE)
shock <- simulate(independent, edges, common_shock = TRUE)
w_base <- simulate(p, edges, revenue_rule = "weights")
w_aware0 <- simulate(independent, edges, revenue_rule = "weights")
w_naive <- simulate(independent, edges, register_naive = TRUE, revenue_rule = "weights")

s_base <- risk_summary(base$total)
s_aware0 <- risk_summary(aware0$total)
s_naive <- risk_summary(naive$total)
s_shock <- risk_summary(shock$total)
s_w <- list(naive = risk_summary(w_naive$total), aware0 = risk_summary(w_aware0$total),
  base = risk_summary(w_base$total))

structure_effect <- unname(s_aware0["var99"] - s_naive["var99"])
correlation_effect <- unname(s_base["var99"] - s_aware0["var99"])
total_effect <- unname(s_base["var99"] - s_naive["var99"])
shock_effect <- unname(s_shock["var99"] - s_aware0["var99"])
w_structure_effect <- unname(s_w$aware0["var99"] - s_w$naive["var99"])

tail_years <- base$total >= var_q(base$total, 0.99)
reg_share_mean <- sum(base$reg) / sum(base$total)
reg_share_tail <- sum(base$reg[tail_years]) / sum(base$total[tail_years])
tvar99 <- mean(base$total[tail_years])
contrib <- sort(tail_contributions(base), decreasing = TRUE)
provider_label <- c(AWS = "AWS", AZURE = "Azure", EQUINIX = "Equinix",
  Bloomberg = "Bloomberg", SWIFT = "SWIFT", EUROCLEAR = "Euroclear")
top_name <- provider_label[[names(contrib)[1]]]

torn <- tornado(params, edges)

n_first <- sum(edges$from_node == "FIRM")
n_domains <- nrow(failure_domains)
cif_share <- failure_domains$n_cif / sum(failure_domains$n_cif)
hhi_domains <- sum(cif_share^2)
hhi_register <- 1 / sum(failure_domains$n_cif)
mean_by <- colMeans(base$by_process)
loss_by_domain <- c(mean_by[c("AWS", "AZURE", "EQUINIX", "Bloomberg", "SWIFT", "EUROCLEAR")])
hhi_loss <- sum((loss_by_domain / sum(loss_by_domain))^2)

n_qualifying <- sum(stats$n[stats$provider %in% c("AWS", "Azure", "Equinix", "SWIFT", "Euroclear")])

# The prose below states these directions. Stop the render if new inputs break one.
stopifnot(
  structure_effect < 0,
  abs(w_structure_effect) < 0.05 * s_base[["var99"]],
  correlation_effect > 0,
  correlation_effect < torn$swing[1],
  reg_share_tail > 0.5,
  grepl("^REGULATORY_COST", torn$parameter_id[1])
)

dir.create("results", showWarnings = FALSE)
jsonlite::write_json(list(
  as_of = as.character(as_of_date(params)), trials = p[["MC_TRIALS"]],
  first_tier = n_first, failure_domains = n_domains,
  bil_rate_eur_per_hour = bil_rate(p),
  base = as.list(s_base), register_naive = as.list(s_naive),
  graph_aware_independent = as.list(s_aware0),
  structure_effect_var99 = structure_effect,
  correlation_effect_var99 = correlation_effect,
  regulatory_share_mean = reg_share_mean, regulatory_share_tail = reg_share_tail,
  top_tail_contributor = top_name, top_tail_contribution = unname(contrib[1]),
  tvar99 = tvar99,
  top_sensitivity = torn$parameter_id[1],
  top_sensitivity_low = torn$var99_low[1], top_sensitivity_high = torn$var99_high[1],
  qualifying_incidents = n_qualifying
), "results/summary.json", auto_unbox = TRUE, pretty = TRUE, digits = NA)
