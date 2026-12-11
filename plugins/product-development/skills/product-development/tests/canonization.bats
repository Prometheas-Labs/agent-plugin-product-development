#!/usr/bin/env bats

# Runs the canonization reference's worked example with tests/helpers/deltas.py.

SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
DELTAS="$SCRIPT_DIR/tests/helpers/deltas.py"
FIXTURE="$SCRIPT_DIR/tests/fixtures/canonization"
START="$FIXTURE/start/features/availability"
EXPECTED="$FIXTURE/expected/features/availability"
RECONCILED="$FIXTURE/reconciled/working-hours/deltas"

# Fails unless grep runs and finds no match. A bare `! grep` mid-test never
# fails a bats test, and a missing file must not pass as "no match".
refute_grep() {
  local rc=0
  grep "$@" >/dev/null || rc=$?
  [ "$rc" -eq 1 ] || { echo "refute_grep $* exited $rc" >&2; return 1; }
}

# Copies the start state into a temp features/ directory.
stage_fixture() {
  WORK="$(mktemp -d)"
  mkdir -p "$WORK/features"
  cp -R "$START" "$WORK/features/availability"
  FEATURE="$WORK/features/availability"
}

@test "fixture: the ratified deltas fail the base check on the drifted FR-02" {
  run python3 "$DELTAS" base-check "$START" "$START/changes/working-hours"
  [ "$status" -eq 1 ]
  grep -qx "FR-02: base text differs from free-busy.md" <<< "$output"
  refute_grep -q "FR-03\|FR-04\|working-hours.feature\|US-00" <<< "$output"
}

@test "fixture: the reconciled deltas pass the base check" {
  run python3 "$DELTAS" base-check "$START" "$START/changes/working-hours" --deltas "$RECONCILED"
  echo "$output"
  [ "$status" -eq 0 ]
}

@test "fixture: canonizing with the reconciled deltas produces the expected bundle" {
  stage_fixture
  run python3 "$DELTAS" canonize "$FEATURE" working-hours --date 2027-03-08 --deltas "$RECONCILED"
  echo "$output"
  [ "$status" -eq 0 ]
  grep -qx "deferred: stories/US-003-working-hours-while-travelling.md stays in changes/archive/2027-03-08-working-hours" <<< "$output"
  run diff -r -x log.md "$EXPECTED" "$FEATURE"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  rm -rf "$WORK"
}

@test "fixture: a fully shipped story changed in meaning reaches the feature root as approved, and the archive keeps it as ratified" {
  stage_fixture
  local reconciled="$WORK/reconciled"
  mkdir -p "$reconciled"
  python3 - "$RECONCILED/free-busy.delta.md" "$reconciled/free-busy.delta.md" <<'PY'
import sys
text = open(sys.argv[1]).read()
entry = "### stories/US-002-set-working-hours.md\n"
approved = (
    "Text:\n\n~~~markdown\n---\ntype: story\ntitle: \"US-002: Set working hours\"\n"
    "description: A member sets working hours so others see the time outside them apart from busy blocks.\n"
    "status: stable\n---\n\n# US-002: Set working hours\n\n**PRD Requirement:** FR-03, FR-02\n\n"
    "## Story\n\nAs a member,\nI want to set the hours of my working day,\n"
    "so that others see when I am outside working hours.\n\n## Acceptance Criteria\n\n"
    "- [ ] I can set the start and end of my working day\n"
    "- [ ] Others see the time outside my working day apart from my busy blocks\n~~~\n"
)
assert entry in text
open(sys.argv[2], "w").write(text.replace(entry, entry + "\n" + approved, 1))
PY
  run python3 "$DELTAS" canonize "$FEATURE" working-hours --date 2027-03-08 --deltas "$reconciled"
  echo "$output"
  [ "$status" -eq 0 ]
  grep -q "apart from my busy blocks" "$FEATURE/stories/US-002-set-working-hours.md"
  refute_grep -q "don't invite me to meetings" "$FEATURE/stories/US-002-set-working-hours.md"
  grep -q "don't invite me to meetings" "$FEATURE/changes/archive/2027-03-08-working-hours/stories/US-002-set-working-hours.md"
  rm -rf "$WORK"
}
