# Fixture: canonizing a change with a deferral, a change in meaning and a rebase

The worked example in `references/canonization.md`, as files. `tests/canonization.bats` runs it with `tests/helpers/deltas.py`.

| Directory | What it holds |
|-----------|---------------|
| `start/features/availability/` | The feature bundle after the ship signal for `working-hours`. Its feature log has the Shipped entry. `tentative-events` was canonized after `working-hours` was ratified, so FR-02 has drifted from the base text `working-hours` recorded. |
| `reconciled/working-hours/deltas/` | The deltas as reconciled by the coverage check and rebased by the base check: FR-03 and the first scenario carry the meaning the maintainer approved, FR-04, US-003 and the time-zone scenario are left out, and FR-02 is rebased. |
| `expected/features/availability/` | The bundle after canonization. The feature spec and the feature-root stories and scenarios hold only what shipped; the archive holds the ratified deltas unchanged apart from their status, with the deferred story and scenario. The log gains the Canonized entry. |
| `expected/shaping/availability--travel-time-zones/` | The shaping item the deferral starts, with a copy of the deferred story. |

The test compares the bundle with `expected/` except for `log.md`, whose entries the canonization workflow writes; separate tests check the log and the shaping item.
