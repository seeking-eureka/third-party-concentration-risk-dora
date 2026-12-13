# Changelog

Fix-list task IDs from the 2026-12-12 critical review.

## Phase 0: reproducible environment
- **T0.1** Added `renv` (`renv.lock`, `.Rprofile`, `renv/activate.R`, `renv/settings.json`).
- **T0.2** Replaced the three `ggplotly()` calls with static ggplot2 figures. The reported failure did not reproduce under ggplot2 4.0.4 / plotly 4.11.0; static output was chosen anyway.
- **T0.3** Removed the committed `index_cache/` and `cache: true`; extended `.gitignore`.
- **T0.4** Removed `simmer`, `mc2d` and the masking workaround; renamed the method to frequency–severity Monte Carlo.
- **T0.5** `theme_brand()` falls back to `sans` when Roboto is not installed.
