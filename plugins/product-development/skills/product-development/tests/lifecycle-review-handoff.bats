#!/usr/bin/env bats

# Runs the check points of scripts/open-questions.py on the handoff fixture:
# a feature's first change, from ratification to the handoff.

SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
OQ="$SCRIPT_DIR/scripts/open-questions.py"
FIXTURE="$SCRIPT_DIR/tests/fixtures/handoff/bundle"
CHANGE="shared-calendars/event-invitations"
CHANGE_DIR="features/shared-calendars/changes/event-invitations"

setup() {
  WORK="$(mktemp -d)"
  cp -R "$FIXTURE" "$WORK/product"
  B="$WORK/product"
}

teardown() {
  rm -rf "$WORK"
}

# Removes the table row that starts with the given question anchor.
drop_row() {
  local file="$1" anchor="$2"
  grep -vF "<a name=\"$anchor\"></a>" "$file" > "$file.tmp"
  mv "$file.tmp" "$file"
}

@test "a comment URL in a Deferred to cell is refused" {
  local prd="$B/$CHANGE_DIR/PRD.md"
  sed -i.bak 's#| this change | maintainer decision | — | — |#| this change | maintainer decision | [comment](https://github.com/example/calendar-sync/issues/4\#issuecomment-1) | 2026-08-20, \#87 |#' "$prd"
  rm "$prd.bak"
  grep -qF "issuecomment-1" "$prd"
  run python3 "$OQ" blocking "$B" "$CHANGE" --level release
  [ "$status" -eq 1 ]
  [[ "$output" == *"OQ-1 Deferred to must be a link to the target question's row"* ]]
}

# --- Handoff fixture: a feature's first change ---

@test "fixture: the bundle is valid and the change passed its design-level check" {
  run python3 "$OQ" check "$B"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  run python3 "$OQ" blocking "$B" "$CHANGE" --level design
  [ "$status" -eq 0 ]
}

@test "fixture: an open implementation-level question holds the handoff" {
  run python3 "$OQ" blocking "$B" "$CHANGE" --level implementation
  [ "$status" -eq 1 ]
  [[ "$output" == *"$CHANGE_DIR/TRD.md#oq-1"* ]]
  [[ "$output" != *"$CHANGE_DIR/PRD.md#oq-1"* ]]
}

@test "fixture: once the question is answered the handoff can be sent" {
  drop_row "$B/$CHANGE_DIR/TRD.md" "oq-1"
  run python3 "$OQ" blocking "$B" "$CHANGE" --level implementation
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
}

@test "fixture: the open release-level questions the handoff carries" {
  drop_row "$B/$CHANGE_DIR/TRD.md" "oq-1"
  run python3 "$OQ" blocking "$B" "$CHANGE" --level release
  [ "$status" -eq 1 ]
  [[ "$output" == *"$CHANGE_DIR/PRD.md#oq-1"* ]]
  [[ "$output" == *"open-questions.md#oq-1"* ]]
}
