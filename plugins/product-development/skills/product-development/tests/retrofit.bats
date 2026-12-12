#!/usr/bin/env bats

# Runs the retrofit guide's finish commands and the shipped scripts on the
# bundle its worked example seeds.

export PYTHONDONTWRITEBYTECODE=1

SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
REF="$SCRIPT_DIR/references/retrofit.md"
PROFILE="$SCRIPT_DIR/scripts/okf-profile.py"
VALIDATOR="$SCRIPT_DIR/tests/vendor/okf/validate.py"
FIXTURE="$SCRIPT_DIR/tests/fixtures/retrofit"

setup() {
  WORK="$(mktemp -d)"
}

teardown() {
  rm -rf "$WORK"
}

@test "the finish commands run as written on the freshly seeded bundle" {
  local bundle="$WORK/product" block line
  cp -R "$FIXTURE" "$bundle"
  # A freshly seeded bundle: the question is recorded, the index not yet regenerated.
  python3 -I - "$bundle/open-questions.md" <<'EOF'
import re, sys
p = sys.argv[1]
t = open(p).read()
t = re.sub(r"(index: begin[^\n]*\n).*?(<!-- open-questions index: end)",
           r"\1No open or deferred questions.\n\2", t, flags=re.S)
open(p, "w").write(t)
EOF
  run python3 "$SCRIPT_DIR/scripts/open-questions.py" check --pending due-date-reminders "$bundle"
  [ "$status" -ne 0 ] || { echo "the seeded index should start stale" >&2; return 1; }
  # The fenced block that runs the profile check.
  block=$(awk '
    /^```/ { if (on && buf ~ /okf-profile\.py" check/) { printf "%s", buf; exit } on = !on; buf = ""; next }
    on { buf = buf $0 "\n" }' "$REF")
  [ -n "$block" ]
  local skill_dir='<skill-dir>' validator='/tmp/okf-validate.py' pending='{unconverted}' docs='docs/product'
  while IFS= read -r line; do
    # <skill-dir> is already quoted in the reference.
    line=${line//"$skill_dir"/$SCRIPT_DIR}
    line=${line//"$validator"/\"$VALIDATOR\"}
    line=${line//"$pending"/due-date-reminders}
    line=${line//"$docs"/\"$bundle\"}
    run bash -c "$line"
    [ "$status" -eq 0 ] || { echo "$line: $output" >&2; return 1; }
  done <<< "$block"
}

@test "fixture: the open-questions check passes with a folder pending" {
  local bundle="$WORK/product"
  cp -R "$FIXTURE" "$bundle"
  run python3 "$SCRIPT_DIR/scripts/open-questions.py" check --pending due-date-reminders "$bundle"
  [ "$status" -eq 0 ] || { echo "open-questions check: $output" >&2; return 1; }
}

@test "fixture: the seeded bundle passes the profile check and the validator, modernization pending" {
  local bundle="$WORK/product"
  cp -R "$FIXTURE" "$bundle"
  run python3 "$PROFILE" index --check --pending due-date-reminders "$bundle"
  [ "$status" -eq 0 ] || { echo "index: $output" >&2; return 1; }
  run python3 "$PROFILE" check --pending due-date-reminders "$bundle"
  [ "$status" -eq 0 ] || { echo "check: $output" >&2; return 1; }
  run python3 "$VALIDATOR" "$bundle"
  [ "$status" -eq 0 ] || { echo "validator: $output" >&2; return 1; }
}
