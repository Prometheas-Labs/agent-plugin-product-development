# Fixture: two canonizations against one feature

The worked example in `references/changes-and-deltas.md` ("Worked example: two parallel changes"), as files. `tests/feature-evolution.bats` runs it with `tests/helpers/deltas.py`.

| Directory | What it holds |
|-----------|---------------|
| `start/shared-calendars/` | The feature bundle with two ratified, shipped changes, `invite-expiry` and `decline-with-note`. Both modify `FR-03` against the same base text. Each change holds its own stories and scenarios. |
| `drafts/shared-calendars--decline-with-note/` | `decline-with-note`'s delta as first drafted, in its shaping directory, adding `FR-12` like `invite-expiry` does. The overlap check flags it; the ratified delta uses `FR-13`. |
| `rebased/decline-with-note/` | `decline-with-note`'s delta rebased onto `FR-03` as `invite-expiry` left it, as confirmed by the maintainer at canonization. |
| `expected/shared-calendars/` | The bundle after both canonizations. `FR-03` keeps both changes' edits, the stories and scenarios sit at the feature root, and the archive holds both changes with their deltas as ratified. |

The test compares everything except `log.md`, whose entries the canonization workflow writes. A separate test checks that each log runs in date order and that the expected log only appends to the start log.
