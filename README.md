# Operational Resilience: Quantifying Third-Party ICT Concentration Risk Under DORA

> A dependency graph model that translates a DORA Register of Information into a
> board-level business interruption loss distribution for a mid-market EU asset manager.

**Author:** Patrick Lefler

**Published:** 2026-05-07

**Rendered:** http://seeking-eureka.com/third-party-concentration-risk-dora/

---

## Introduction

A dependency-graph loss model for ICT third-party concentration risk under DORA Article 29. It maps a representative €35B AUM EU asset manager's dependencies, including sub-outsourced links, and simulates lost fee revenue and incident-handling cost. The perimeter is mapped against the European Supervisory Authorities' list of 19 Critical ICT Third-Party Providers (18 November 2025). The loss model covers the listed providers in the firm's graph (AWS, Azure, Equinix, Bloomberg) plus SWIFT and Euroclear, which are critical infrastructures outside that regime.

---

## Overview

Annual outage counts per provider are Poisson, linked by a Gaussian copula. Each outage is propagated through the graph, revenue is charged once per incident, and incidents meeting the Delegated Regulation (EU) 2024/1772 thresholds add a handling cost. A Register-naive counterfactual and a common-shock model are run on the same random numbers. Most inputs are assumptions; every one is labelled in `data/parameters.csv`.

---

## Tech Stack

| Component | Detail |
|---|---|
| **Language** | R |
| **Framework** | [Quarto](https://quarto.org/) |
| **Network modeling** | `igraph`, `tidygraph`, `ggraph` |
| **Simulation** | Vectorized frequency–severity Monte Carlo in base R (`R/model.R`) |
| **Visualization** | `ggplot2` |
| **Environment and tests** | `renv`, `testthat` |
| **Tables** | `kableExtra` |
| **Output** | Quarto website in `docs/` |

---

## Repository Structure

```
├── index.qmd, network.qmd, method.qmd, results.qmd,
│   reproducibility.qmd, license.qmd   # Website pages
├── R/                         # model.R (simulator), 00_setup.R, 01_analysis.R
├── data/
│   ├── *_incidents.csv        # Incident records with verification flags
│   ├── ctpp_list_2025-11-18.csv
│   ├── parameters.csv         # All model inputs
│   └── dependency_graph.csv, graph.rds, node_attributes.csv,
│       failure_domains.csv, ctpp_impact.csv   # Built by build_graph.R
├── scripts/                   # fetch, validate, build graph, update README
├── tests/                     # testthat
├── results/summary.json       # Headline numbers, written by the render
├── docs/                      # Published website
├── theme.scss, assets/        # Site styling and logo
├── run_all.R
└── renv.lock
```

---

## Methodology

See the rendered page. The loss is a proxy (fee revenue over outage hours plus handling cost), not a full estimate of interruption cost.

---

## Key Findings

<!-- findings:start -->
- The 8 first-tier dependencies form 6 failure domains. Base-case annual loss: mean €0.89M, VaR 95 €2.40M, VaR 99 €3.49M.
- Shared hosting changes VaR 99 by −€0.10M against a model that treats each Register entry as independent; assumed correlation changes it by +€0.23M.
- Incident handling and regulatory cost make up 76% of losses in the worst 1% of years.
- The result rests mainly on assumptions: only 2 incidents qualify, and moving `REGULATORY_COST_P90` across its range takes VaR 99 from €2.41M to €9.08M.
<!-- findings:end -->

---

## How to Rebuild

```sh
git clone https://github.com/seeking-eureka/third-party-concentration-risk-dora.git
cd third-party-concentration-risk-dora
Rscript -e 'renv::restore()'
Rscript run_all.R
```

---

## Data Sources

| Provider | Source | Tier |
|---|---|---|
| AWS | status.aws.amazon.com RSS feeds | A |
| Azure | azure.status.microsoft Atom feed + Microsoft PPIRs | A |
| GCP | status.cloud.google.com/incidents.json | A |
| Equinix | equinixstatus.com Statuspage API | A |
| SAP Cloud | api.status.sap.com / SAP Trust Center | A |
| Salesforce EU | api.status.salesforce.com/v1/incidents | A |
| SWIFT | swift.com public disclosures | B |
| Euroclear | ECB post-mortem of the February 2025 T2S incident; trade press | B |
| Clearstream | Same T2S incident (not modeled) | B |
| CTPP list | ESAs Joint Oversight Committee, 18 November 2025 | Reference |

---

## License

This project is licensed under the MIT License. See `LICENSE` for details.

---

## Contact

Patrick Lefler — [LinkedIn](https://www.linkedin.com/in/patricklefler/) | [patricklefler.github.io](https://patricklefler.github.io) | [Substack](https://substack.com/@pflefler)
