# Response to the 2026-12-12 critical review

Branch `fix/critical-review`. Nothing has been pushed. Details per task are in `CHANGELOG.md`.

## Task to commit

| Tasks | Commit | Note |
|---|---|---|
| T0.1 to T0.5 | b850591 | |
| T1.1 to T1.7, T3.5 | f872e4a | T1.7 finished in ff3ddd5 |
| T2.1 to T2.6, T3.1 to T3.4, T3.6, T4.1 to T4.3, T5.1 to T5.7, T6.1 to T6.9 | 01f5974 | T2.6 optional component skipped |
| T7.1 to T7.7, T8.1 to T8.5 | ff3ddd5 | T8.5 optional workflow skipped |

## Before and after

| Base case | Before | After |
|---|---|---|
| VaR 95 | €1.9M | €2.40M |
| VaR 99 | €2.9M | €3.49M |

## What the corrected model does not support

- **Shared dependencies do not raise the loss.** The graph-aware VaR 99 (no correlation) is €3.26M against €3.36M Register-naive. With revenue split across services the two are about equal.
- **AWS is not the largest tail contributor.** Azure is, because its assumed rate is highest.
- **Failures do not "compound".** The common-shock model moves VaR 99 by under €0.01M against independence.

## Departures from the fix list

- T3.2 and T6.x: AWS rate changed from 0.2 to 0.167 (Jeffreys posterior).
- T6.3, T6.8: no Azure or Equinix incident row could be used, so the previous values are kept as assumptions.
- T5.1: `copula` replaced by an equivalent Cholesky construction to share random numbers.

## Open items

- The ESAs update the CTPP list yearly. No 2026 list was found in a search on 2026-12-12; check before publishing.
- Source tracing used one search per row. Better sources may exist for the excluded Azure and Equinix rows.
- `scripts/fetch_incidents.R` was repointed to `data/raw/` but not re-run.
