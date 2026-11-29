# Fixture: a feature merge

The merge in `references/feature-bundles.md` ("Worked example: a merge"), reduced to one facet per feature. `tests/feature-evolution.bats` runs it with `tests/helpers/deltas.py`.

| Directory | What it holds |
|-----------|---------------|
| `start/` | Two features that both have a `sharing.md` facet. The shipped change `absorb-calendar-links` in `shared-calendars` adds the calendar-links units to `shared-calendars/sharing.md` and, through the feature-qualified delta `deltas/calendar-links/sharing.delta.md`, removes them from `calendar-links/sharing.md`. `FR-01` and `FR-02` are taken in `shared-calendars`, so they arrive as `FR-03` and `FR-04`; `FR-09` is free there and keeps its ID. |
| `drafts/` | Three changes in shaping: `calendar-links--link-expiry` modifies `calendar-links` `FR-01`, which the merge removes; `shared-calendars--share-roles` modifies `shared-calendars` `FR-01`, a different unit with the same ID; and `shared-calendars--link-expiry`, a change with the same name as one in `calendar-links`, modifies `calendar-links` `FR-01` through a feature-qualified delta. |
| `expected/shared-calendars/` | The bundle after canonization. The `calendar-links` bundle is deleted because no spec units remain in it. |

The test compares everything except `log.md`.
