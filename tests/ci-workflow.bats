#!/usr/bin/env bats

REPO_ROOT="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
WORKFLOW="$REPO_ROOT/.github/workflows/tests.yml"
DEV_DOC="$REPO_ROOT/docs/development.md"

# Runs a Python snippet against the parsed workflow, bound to `workflow`.
# PyYAML reads the bare `on` key as boolean true, so `triggers` is provided.
workflow_py() {
  python3 - "$WORKFLOW" "$1" <<'PY'
import sys
import yaml

with open(sys.argv[1], encoding="utf-8") as handle:
    workflow = yaml.safe_load(handle)
triggers = workflow.get("on", workflow.get(True))
exec(sys.argv[2])
PY
}

# Prints the bats suite paths from the "Running Tests" block of
# docs/development.md, one per line, sorted.
documented_suites() {
  awk '
    /^## Running Tests/ { in_section = 1; next }
    in_section && /^## / { exit }
    in_section && /^```/ { in_block = !in_block; next }
    in_section && in_block && /^nix develop -c bats / { print $5 }
  ' "$DEV_DOC" | sort
}

# Prints the suite paths from the workflow matrix, one per line, sorted.
workflow_suites() {
  workflow_py '
for job in workflow["jobs"].values():
    for suite in job.get("strategy", {}).get("matrix", {}).get("suite", []):
        print(suite)
' | sort
}

@test "workflow file exists" {
  [ -f "$WORKFLOW" ]
}

@test "pull_request trigger has no branch or path filter" {
  run workflow_py '
pr = triggers["pull_request"] if "pull_request" in triggers else sys.exit("no pull_request trigger")
filters = sorted(set(pr or {}) & {"branches", "branches-ignore", "paths", "paths-ignore"})
if filters:
    sys.exit("pull_request has filters: " + ", ".join(filters))
'
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
}

@test "push trigger runs on main" {
  run workflow_py '
push = triggers.get("push") or sys.exit("no push trigger")
if push.get("branches") != ["main"]:
    sys.exit("push branches are %r, expected [main]" % push.get("branches"))
'
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
}

@test "documented suites are found" {
  run documented_suites
  [ "$status" -eq 0 ]
  [ -n "$output" ] || { echo "no suites found under Running Tests" >&2; return 1; }
}

@test "workflow runs exactly the suites listed in docs/development.md" {
  run diff <(documented_suites) <(workflow_suites)
  [ "$status" -eq 0 ] || {
    echo "suites differ (< docs, > workflow):" >&2
    echo "$output" >&2
    return 1
  }
}

@test "each suite job runs bats through the flake dev shell" {
  run workflow_py '
for name, job in workflow["jobs"].items():
    if "suite" not in job.get("strategy", {}).get("matrix", {}):
        continue
    commands = " ".join(step.get("run", "") for step in job["steps"])
    if "nix develop -c bats" not in commands:
        sys.exit("job %s does not run nix develop -c bats" % name)
    if job["strategy"].get("fail-fast", True):
        sys.exit("job %s must set fail-fast: false so every suite reports" % name)
'
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
}

@test "third-party actions are pinned to full commit SHAs with a version comment" {
  run grep -nE '^[[:space:]]*-?[[:space:]]*uses:' "$WORKFLOW"
  [ "$status" -eq 0 ] || { echo "no uses: lines found" >&2; return 1; }
  local unpinned
  unpinned="$(printf '%s\n' "$output" | grep -vE 'uses: [^@[:space:]]+@[0-9a-f]{40} # v[0-9][^[:space:]]*$' || true)"
  [ -z "$unpinned" ] || {
    echo "actions not pinned to a SHA with a # vX comment:" >&2
    echo "$unpinned" >&2
    return 1
  }
}
