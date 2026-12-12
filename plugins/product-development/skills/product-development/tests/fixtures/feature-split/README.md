# Fixture: a feature split

A split that moves calendar links out of `shared-calendars` into a new feature, `calendar-links`. `tests/feature-evolution.bats` runs it with `tests/helpers/deltas.py`.

| Directory | What it holds |
|-----------|---------------|
| `start/shared-calendars/` | The source feature after the split's promotion PR merged and the ship signal fired. It owns the change `split-calendar-links`, whose deltas remove `FR-03` and `FR-04` from `sharing.md` and, through feature-qualified deltas under `deltas/calendar-links/`, write the new feature's `sharing.md` facet and complete its overview. Its log records the split. |
| `start/calendar-links/` | The receiving bundle as the promotion PR initialized it, like a first version: a metadata-only overview and a log whose Ratified entry names the owning change. |
| `expected/` | Both bundles after canonization. `FR-03` and `FR-04` keep their IDs, which `calendar-links` has not used. |

The test compares everything except `log.md`.
