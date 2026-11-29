# Fixture: a feature's first version

A feature bundle from the ratification of its first change, `event-invitations`, to its first canonization. `tests/feature-evolution.bats` runs it with `tests/helpers/deltas.py`.

| Directory | What it holds |
|-----------|---------------|
| `start/shared-calendars/` | The bundle after ratification and the ship signal: a metadata-only overview (front matter, title and History, with no behavior claims and no links to facets that don't exist yet), the log and the change. |
| `expected/shared-calendars/` | The bundle after canonization. The overview delta's `DOCUMENT` entry completes the overview; each facet delta's `DOCUMENT` entry writes the invitations or reminders facet spec's front matter, title and summary, and its added units follow. |
| `reconciled-partial/deltas/` | The deltas as reconciled when the reminders shipped later than the rest: the reminders delta is left out, and the overview's `New text:` drops the reminders sentence and the Reminders row, with the maintainer's approval. |

The test compares everything except `log.md`.
