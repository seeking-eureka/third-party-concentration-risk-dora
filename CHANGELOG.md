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

## Phases 2 to 6: model, data and calibration (one commit; they share one engine)

### Loss accounting
- **T2.1** Revenue rate computed from AUM, fee and hours: €14,983 per hour (was €1,490, a factor-of-ten error).
- **T2.2** Revenue charged once per incident; `service_weight` variant kept as a sensitivity.
- **T2.3** At most one handling-cost draw per provider incident.
- **T2.4** Major-incident test follows Delegated Regulation (EU) 2024/1772. Data-loss, reputational and recurring-incident routes are not modeled.
- **T2.5** Loss decomposition table added.
- **T2.6** Loss concept documented. The optional settlement-penalty component was skipped.

### Structure
- **T3.1** 8 first-tier dependencies form 6 failure domains; HHI added.
- **T3.2** Register-naive counterfactual compared under common random numbers. **The structure effect is negative**: shared hosting lowers VaR 99 when revenue is charged once per incident.
- **T3.3** Network figure legend and colors corrected.
- **T3.4** GCP removed from the model (it has no edges).
- **T3.6** Bloomberg added as a modeled CTPP with assumed rate and duration.

### Correlation
- **T4.1** Induced count correlation table. **T4.2** Common-shock alternative added; the "compounding" narrative was removed because the model does not support it. **T4.3** Justifications corrected.

### Sensitivities and attribution
- **T5.1 to T5.4** One vectorized simulator (`R/model.R`) with common random numbers; the two buggy inline sensitivities are gone. The `copula` package was replaced by the equivalent Cholesky construction so that draws can be reused.
- **T5.5** Every parameter with a range is tested. **T5.6** Scenario table and tornado chart. **T5.7** Euler allocation; contributions sum to TVaR 99.

### Calibration data
- **T6.1** Fixed window ending at `AS_OF_DATE` (2026-05-07).
- **T6.2** Empirical values are computed from the CSVs; `*_OVERRIDE` rows mark assumptions that replace data.
- **T6.3, T6.7, T6.8** Inclusion rule applied. No Azure or Equinix row qualifies. The LD9 outage dated January 2024 is from January 2017. The Azure and Equinix values are retained as assumptions.
- **T6.4** Euroclear sigma is a parameter. Its duration is 10.22 h from the ECB post-mortem (was 13.0 h).
- **T6.5** Exact Poisson intervals. **T6.6** AWS rate is a Jeffreys posterior mean (0.167), tested up to 1.0.
- **T6.9** Settlement window is business days only and applied to the share of each outage inside it.
- The unused SAP and Salesforce parameter rows were removed (their incident files remain).
- `data/azure_manual_seed.csv` (a duplicate of the Azure incidents) was deleted; `fetch_incidents.R` now writes to `data/raw/` so it cannot overwrite curated files.

## Phase 7: document, README and consistency
- **T7.1** Result numbers are inline R; README findings are written from `results/summary.json` by `scripts/update_readme.R`.
- **T7.2** VaR is unconditional everywhere. **T7.3, T7.4** Findings and captions rewritten from the new output; the render stops if the stated directions no longer hold.
- **T7.5** README rewritten; live link fixed. **T7.6** `_quarto.yml` title fixed; `_brand.yml` references removed or superseded. **T7.7** Limitations section added.

## Phase 8: repository hygiene
- **T8.1** Removed temp files, stray HTML and `_files/` folders. **T8.2** `output-dir: docs`; root `index.html` deleted (Pages serves `main:/docs`).
- **T8.3** `.gitignore` extended. **T8.4** `run_all.R`. **T8.5** `testthat` tests; the optional GitHub Actions workflow was skipped.

## Website conversion
- Split the single page into Overview, Network, Method, Results and Reproducibility, plus `license.qmd`.
- Added the sidebar layout, logo, favicon, standard footer and `theme.scss`; renamed `LICENSE.md` to `LICENSE`.
- Shared code moved to `R/00_setup.R` and `R/01_analysis.R`. No `freeze` or cache.
- Restored the correction notice in `INSTRUCTIONS.md`, which an earlier edit had removed by mistake.

## Reader notes
- Added "How to read" and "What it tells you" notes under the 17 code-generated tables and plots. Hand-typed tables have none.
- Removed the two primer callouts on Results, shortened captions and moved overlapping commentary into the notes.
- Removed the "Lost revenue" and "Incident handling" columns from the loss summary table; the percentage table carries the split.
