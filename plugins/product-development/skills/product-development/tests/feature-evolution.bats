#!/usr/bin/env bats

# Tests for the 0.2.0 change model: feature bundles, changes, deltas,
# the overlap and base checks, logs, and the durable-tense rules.

SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../../.." && pwd)"
ADR_DIR="$REPO_ROOT/docs/adr"

# Fails unless grep runs and finds no match. A bare `! grep` mid-test never
# fails a bats test, and a missing file must not pass as "no match".
refute_grep() {
  local rc=0
  grep "$@" >/dev/null || rc=$?
  [ "$rc" -eq 1 ] || { echo "refute_grep $* exited $rc" >&2; return 1; }
}

# Prints a file with wrapped lines joined, so a sentence matches wherever
# it breaks.
joined() {
  tr -s '\n ' '  ' < "$1"
}

# --- ADRs ---

@test "ADR 0002 records deltas with base text, canonized at ship" {
  local adr="$ADR_DIR/0002-deltas-with-base-text-canonized-at-ship.md"
  [ -f "$adr" ]
  grep -q "^## Considered options" "$adr"
  grep -q "^## Consequences" "$adr"
  grep -q "base text" "$adr"
  grep -q "overlap check" "$adr"
  grep -q "base check" "$adr"
  grep -qi "canoniz" "$adr"
  grep -q "OpenSpec" "$adr"
}

@test "ADR 0003 records product documents as one OKF bundle with closed types and open tags" {
  local adr="$ADR_DIR/0003-product-documents-form-one-okf-bundle.md"
  [ -f "$adr" ]
  grep -q "^## Considered options" "$adr"
  grep -q "^## Consequences" "$adr"
  grep -q '`docs/product/`' "$adr"
  grep -q 'okf_version: "0.3"' "$adr"
  grep -q "closed" "$adr"
  grep -q '`tags`' "$adr"
  for type in constitution vision research-note idea shaping feature-spec-overview \
      feature-spec-facet prd trd delta story delivery-plan open-questions; do
    grep -q "\`$type\`" "$adr" || { echo "ADR 0003 misses type $type" >&2; return 1; }
  done
  grep -q "draft" "$adr"
  grep -q "stable" "$adr"
  grep -q "deprecated" "$adr"
}
