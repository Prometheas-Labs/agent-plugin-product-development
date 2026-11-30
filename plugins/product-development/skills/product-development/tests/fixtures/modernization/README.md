# Fixture: modernizing a feature folder written with 0.1.0

The worked example in `references/modernization.md`, as files. `tests/modernization.bats` checks the converted result against the start state.

| Directory | What it holds |
|-----------|---------------|
| `start/` | A synthetic repository written with skill 0.1.0. `docs/product/features/event-reminders/` holds one PRD and one TRD, edited in place, each with a status field and a changelog table, plus a story and a scenario file. The PRD's FR-4 never shipped, its FR-2 disagrees with the code, and its Problem section holds a market detail. `docs/plans/` holds a committed implementation plan. `src/reminders/schedule.ts` stands for the shipped code. A second 0.1.0 folder, `features/calendar-sharing/`, waits for its own modernization PR. |
| `expected/` | The same repository after modernization. The original PRD and TRD sit unchanged in `changes/archive/2026-04-20-initial/`, with no front matter. The feature spec describes shipped behavior only, with FR-2 as the maintainer ruled. FR-4 is a change in `shaping/`. The market detail is in a research note. The feature log carries the changelog rows, the ruling and the modernization. No plan remains, and the code is unchanged. `features/calendar-sharing/` is untouched: the scoped profile check passes for `event-reminders`, and the whole-bundle check fails on `calendar-sharing` until it is converted too. |

`expected/docs/product/` has no generated `index.md` files: the bundle sits inside the fixture, and a root `index.md` there would be a nested bundle root to OKF tools that read the whole fixture. The test copies the bundle, generates its indexes with `scripts/okf-profile.py index`, and runs the profile checks on the copy.
