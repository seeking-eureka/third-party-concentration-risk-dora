# Builds the firm's dependency graph and failure-domain outputs.
# Run from the project root: Rscript scripts/build_graph.R

suppressPackageStartupMessages({
  library(igraph)
  library(tidyverse)
})

# service_weight: share of firm revenue exposed per first-tier service. Used only
# by the partial-impairment sensitivity; a structured assumption, summing to 1.
edges <- tribble(
  ~from_node, ~to_node, ~edge_type, ~criticality, ~sub_outsourcing_tier, ~service_category, ~service_weight, ~notes,
  "FIRM", "AWS", "direct", "CIF", 1L, "cloud_infrastructure", 0.25,
  "Primary cloud: portfolio management system and data lake on AWS eu-central-1",
  "FIRM", "AZURE", "direct", "CIF", 1L, "cloud_infrastructure", 0.15,
  "Microsoft 365 / Entra ID identity layer",
  "FIRM", "TradeSaaS", "direct", "CIF", 1L, "order_management", 0.25,
  "Third-party EMS/OMS SaaS",
  "TradeSaaS", "AWS", "sub_outsourced", "CIF", 2L, "order_management", NA,
  "TradeSaaS hosted on AWS eu-west-1 (illustrative)",
  "FIRM", "Bloomberg", "direct", "CIF", 1L, "market_data", 0.10,
  "Terminal and B-PIPE data feed",
  "FIRM", "EUROCLEAR", "direct", "CIF", 1L, "settlement_custody", 0.05,
  "Direct Euroclear Bank participant",
  "FIRM", "RegReportSaaS", "direct", "non_CIF", 1L, "regulatory_reporting", 0.05,
  "SaaS regulatory reporting platform",
  "RegReportSaaS", "AZURE", "sub_outsourced", "non_CIF", 2L, "regulatory_reporting", NA,
  "RegReportSaaS hosted on Azure West Europe (illustrative)",
  "FIRM", "EQUINIX", "direct", "CIF", 1L, "network_connectivity", 0.10,
  "Co-location at Equinix FR2 Frankfurt",
  "FIRM", "SWIFT", "direct", "CIF", 1L, "settlement_custody", 0.05,
  "SWIFT messaging participant"
)

ctpp_list <- read_csv("data/ctpp_list_2025-11-18.csv", show_col_types = FALSE)
designated <- ctpp_list$graph_node[!is.na(ctpp_list$graph_node)]
# Critical financial-market infrastructures that sit outside the CTPP regime
critical_fmi <- c("SWIFT", "EUROCLEAR")

edges <- edges |> mutate(ctpp_designated = to_node %in% designated, .after = service_weight)

nodes <- tibble(name = unique(c(edges$from_node, edges$to_node))) |>
  mutate(
    node_type = case_when(
      name == "FIRM" ~ "firm",
      name %in% c("TradeSaaS", "RegReportSaaS") ~ "vendor",
      name %in% critical_fmi ~ "fmi",
      .default = "provider"
    ),
    ctpp_designated = name %in% designated,
    critical_fmi = name %in% critical_fmi,
    any_cif = name %in% unlist(edges[edges$criticality == "CIF", c("from_node", "to_node")])
  )

g <- graph_from_data_frame(
  rename(edges, from = from_node, to = to_node), directed = TRUE, vertices = nodes
)

first_tier <- edges$to_node[edges$from_node == "FIRM"]

stopifnot(
  "graph must be acyclic" = is_dag(g),
  "designated set must match the official list" =
    setequal(nodes$name[nodes$ctpp_designated], c("AWS", "AZURE", "EQUINIX", "Bloomberg")),
  "official list must hold 19 entities" = nrow(ctpp_list) == 19,
  "service weights must not exceed 1" = sum(edges$service_weight, na.rm = TRUE) <= 1 + 1e-9
)

# A failure domain is a connected component of the graph once FIRM is removed:
# first-tier dependencies that share an underlying provider fall in one domain.
membership <- components(delete_vertices(g, "FIRM"), mode = "weak")$membership
cif_services <- edges$to_node[edges$from_node == "FIRM" & edges$criticality == "CIF"]

domains <- tibble(service = first_tier, component = membership[first_tier]) |>
  summarise(
    provider = {
      hosts <- edges$to_node[edges$from_node %in% service]
      if (length(hosts) > 0) paste(unique(hosts), collapse = ", ") else first(service)
    },
    services_at_risk = paste(service, collapse = ", "),
    n_services = n(),
    n_cif = sum(service %in% cif_services),
    .by = component
  ) |>
  mutate(domain_id = row_number(), contains_cif = n_cif > 0, .before = 1) |>
  select(-component)

impact <- map(set_names(nodes$name[nodes$node_type %in% c("provider", "fmi")]), \(p) {
  intersect(subcomponent(g, p, mode = "in")$name, first_tier)
}) |>
  enframe(name = "provider", value = "impacted_service") |>
  unnest(impacted_service)

write_csv(edges, "data/dependency_graph.csv")
write_csv(nodes, "data/node_attributes.csv")
write_csv(domains, "data/failure_domains.csv")
write_csv(impact, "data/ctpp_impact.csv")
saveRDS(g, "data/graph.rds")

message(sprintf("%d first-tier dependencies, %d failure domains", length(first_tier), nrow(domains)))
