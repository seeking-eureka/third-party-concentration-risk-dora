# Changelog

Fix-list task IDs from the 2026-12-12 critical review.

## Phase 0: reproducible environment
- **T0.1** Added `renv` (`renv.lock`, `.Rprofile`, `renv/activate.R`, `renv/settings.json`).
- **T0.2** Replaced the three `ggplotly()` calls with static ggplot2 figures. The reported failure did not reproduce under ggplot2 4.0.4 / plotly 4.11.0; static output was chosen anyway.
- **T0.3** Removed the committed `index_cache/` and `cache: true`; extended `.gitignore`.
- **T0.4** Removed `simmer`, `mc2d` and the masking workaround; renamed the method to frequency–severity Monte Carlo.
- **T0.5** `theme_brand()` falls back to `sans` when Roboto is not installed.

## Phase 1: factual and regulatory corrections
- **T1.1** Designation flags corrected: SWIFT and Euroclear `FALSE`, Bloomberg `TRUE`; asserted in `scripts/build_graph.R`.
- **T1.2** Added `data/ctpp_list_2025-11-18.csv` (text checked against the ESMA PDF; categories are our own labels). Flags are joined from it.
- **T1.3** Rewrote the CTPP subsection.
- **T1.4** Concentration assessment is Article 29; RTS 2025/532 link is Article 3(1)(i); references fixed with EUR-Lex URLs.
- **T1.5** DORA entered into force 16 January 2023; applies since 17 January 2025.
- **T1.6** Corrected the INSTRUCTIONS.md decision log and dependency table.
- **T1.7** Scope wording corrected (also in Phase 7). The YAML abstract was removed, following the project rule that rQuarto pages have no abstract.
- **T3.5** (done here) Deleted the duplicate root `build_graph.R`.
