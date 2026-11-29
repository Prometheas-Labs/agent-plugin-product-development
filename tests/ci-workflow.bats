#!/usr/bin/env bats

REPO_ROOT="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
WORKFLOW="$REPO_ROOT/.github/workflows/tests.yml"
DEV_DOC="$REPO_ROOT/docs/development.md"
CHECK="$REPO_ROOT/tests/ci-workflow-check.py"

# Runs one check from tests/ci-workflow-check.py. Optional second and
# third arguments replace the workflow and docs paths.
check() {
  python3 "$CHECK" "$1" --workflow "${2:-$WORKFLOW}" --doc "${3:-$DEV_DOC}"
}

# Copies <source> to $BATS_TEST_TMPDIR/<name> with the first <old>
# replaced by <new>, and prints the copy's path. Fails when <old> is
# absent, so a stale fixture cannot pass silently.
broken_copy() {
  python3 - "$1" "$BATS_TEST_TMPDIR/$2" "$3" "$4" <<'PY'
import sys

source, target, old, new = sys.argv[1:]
with open(source, encoding="utf-8") as handle:
    text = handle.read()
if old not in text:
    sys.exit("broken_copy: text not found in %s: %r" % (source, old))
with open(target, "w", encoding="utf-8") as handle:
    handle.write(text.replace(old, new, 1))
print(target)
PY
}

# Passes when the check passes; prints its output otherwise.
assert_check_passes() {
  run check "$@"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
}

# Passes when the check exits 1 with output containing <expected>.
# Usage: assert_check_rejects <expected> <check> [workflow] [doc]
assert_check_rejects() {
  local expected="$1"
  shift
  run check "$@"
  [ "$status" -eq 1 ] || { echo "check $1 exited $status, expected 1: $output" >&2; return 1; }
  [[ "$output" == *"$expected"* ]] || {
    echo "check $1 failed without mentioning '$expected':" >&2
    echo "$output" >&2
    return 1
  }
}

@test "workflow file exists" {
  [ -f "$WORKFLOW" ]
}

@test "every pull request and each push to main trigger the workflow" {
  assert_check_passes triggers
}

@test "triggers check rejects a pull_request branch filter" {
  local workflow
  workflow="$(broken_copy "$WORKFLOW" tests.yml "  pull_request:
" "  pull_request:
    branches: [main]
")"
  assert_check_rejects "pull_request has filters: branches" triggers "$workflow"
}

@test "triggers check rejects pull_request types without synchronize and reopened" {
  local workflow
  workflow="$(broken_copy "$WORKFLOW" tests.yml "  pull_request:
" "  pull_request:
    types: [opened]
")"
  assert_check_rejects "pull_request types must include opened, reopened, synchronize" triggers "$workflow"
}

@test "triggers check accepts explicit pull_request types that include the defaults" {
  local workflow
  workflow="$(broken_copy "$WORKFLOW" tests.yml "  pull_request:
" "  pull_request:
    types: [opened, synchronize, reopened, ready_for_review]
")"
  assert_check_passes triggers "$workflow"
}

@test "triggers check rejects a push trigger on another branch" {
  local workflow
  workflow="$(broken_copy "$WORKFLOW" tests.yml "branches: [main]" "branches: [develop]")"
  assert_check_rejects "push branches are ['develop'], expected ['main']" triggers "$workflow"
}

@test "triggers check rejects a push path filter" {
  local workflow
  workflow="$(broken_copy "$WORKFLOW" tests.yml "    branches: [main]
" "    branches: [main]
    paths: [plugins/**]
")"
  assert_check_rejects "push has filters: paths" triggers "$workflow"
}

@test "push runs never cancel each other; pull request runs cancel superseded ones" {
  assert_check_passes concurrency
}

@test "concurrency check rejects one group shared by all pushes to main" {
  local workflow
  workflow="$(broken_copy "$WORKFLOW" tests.yml \
    "github.event_name == 'pull_request' && github.ref || github.run_id" \
    "github.ref")"
  assert_check_rejects "two pushes to main share concurrency group" concurrency "$workflow"
}

@test "concurrency check rejects pull request runs that do not cancel" {
  local workflow
  workflow="$(broken_copy "$WORKFLOW" tests.yml \
    "cancel-in-progress: \${{ github.event_name == 'pull_request' }}" \
    "cancel-in-progress: false")"
  assert_check_rejects "pull request runs must set cancel-in-progress" concurrency "$workflow"
}

@test "concurrency check rejects a group per pull request commit" {
  local workflow
  workflow="$(broken_copy "$WORKFLOW" tests.yml \
    "github.event_name == 'pull_request' && github.ref || github.run_id" \
    "github.run_id")"
  assert_check_rejects "commits on one pull request get different groups" concurrency "$workflow"
}

@test "workflow runs exactly the suites listed in docs/development.md" {
  assert_check_passes suites
}

@test "suites check rejects a documented suite missing from the matrix" {
  local doc
  doc="$(broken_copy "$DEV_DOC" development.md \
    "nix develop -c bats tests/ci-workflow.bats" \
    "nix develop -c bats tests/ci-workflow.bats
nix develop -c bats tests/missing.bats")"
  assert_check_rejects "in docs but not in the workflow matrix: tests/missing.bats" \
    suites "$WORKFLOW" "$doc"
}

@test "suites check reads indented suite lines in the docs block" {
  local doc
  doc="$(broken_copy "$DEV_DOC" development.md \
    "nix develop -c bats tests/ci-workflow.bats" \
    "nix develop -c bats tests/ci-workflow.bats
  nix develop -c bats tests/indented.bats")"
  assert_check_rejects "in docs but not in the workflow matrix: tests/indented.bats" \
    suites "$WORKFLOW" "$doc"
}

@test "suites check rejects an unrecognized command in the docs block" {
  local doc
  doc="$(broken_copy "$DEV_DOC" development.md \
    "nix develop -c bats tests/ci-workflow.bats" \
    "nix develop --command bats tests/ci-workflow.bats")"
  assert_check_rejects "unrecognized command in Running Tests" suites "$WORKFLOW" "$doc"
}

@test "suites check rejects a matrix suite missing from docs" {
  local workflow
  workflow="$(broken_copy "$WORKFLOW" tests.yml \
    "          - tests/ci-workflow.bats" \
    "          - tests/ci-workflow.bats
          - tests/undocumented.bats")"
  assert_check_rejects "in the workflow matrix but not in docs: tests/undocumented.bats" \
    suites "$workflow"
}

@test "suites check fails when docs have no Running Tests section" {
  local doc
  doc="$(broken_copy "$DEV_DOC" development.md "## Running Tests" "## Tests")"
  assert_check_rejects "no '## Running Tests' section" suites "$WORKFLOW" "$doc"
}

@test "each matrix suite runs through the flake dev shell and can fail the job" {
  assert_check_passes matrix
}

@test "matrix check rejects a suite dropped by matrix.exclude" {
  local workflow
  workflow="$(broken_copy "$WORKFLOW" tests.yml \
    "          - plugins/branch-guard/tests
" \
    "          - plugins/branch-guard/tests
        exclude:
          - suite: plugins/branch-guard/tests
")"
  assert_check_rejects "matrix may only define suite" matrix "$workflow"
}

@test "matrix check rejects a hardcoded suite path in the run step" {
  local workflow
  workflow="$(broken_copy "$WORKFLOW" tests.yml \
    'run: nix develop -c bats "$SUITE"' \
    'run: nix develop -c bats tests/ci-workflow.bats')"
  assert_check_rejects "must run exactly" matrix "$workflow"
}

@test "matrix check rejects a run step that swallows failures" {
  local workflow
  workflow="$(broken_copy "$WORKFLOW" tests.yml \
    'run: nix develop -c bats "$SUITE"' \
    'run: nix develop -c bats "$SUITE" || true')"
  assert_check_rejects "must run exactly" matrix "$workflow"
}

@test "matrix check rejects continue-on-error on the suite job" {
  local workflow
  workflow="$(broken_copy "$WORKFLOW" tests.yml \
    "    runs-on: ubuntu-latest
" \
    "    runs-on: ubuntu-latest
    continue-on-error: true
")"
  assert_check_rejects "continue-on-error" matrix "$workflow"
}

@test "matrix check rejects continue-on-error on the run step" {
  local workflow
  workflow="$(broken_copy "$WORKFLOW" tests.yml \
    "      - name: Run suite
" \
    "      - name: Run suite
        continue-on-error: true
")"
  assert_check_rejects "continue-on-error" matrix "$workflow"
}

@test "matrix check rejects fail-fast" {
  local workflow
  workflow="$(broken_copy "$WORKFLOW" tests.yml "fail-fast: false" "fail-fast: true")"
  assert_check_rejects "fail-fast: false" matrix "$workflow"
}

@test "third-party actions are pinned to full commit SHAs with a version comment" {
  assert_check_passes pins
}

@test "pins check rejects a tag-pinned action in a flow-style step" {
  local workflow
  workflow="$(broken_copy "$WORKFLOW" tests.yml "      - name: Run suite
" "      - {uses: actions/setup-python@v5}
      - name: Run suite
")"
  assert_check_rejects "not pinned to a full commit SHA: actions/setup-python@v5" pins "$workflow"
}

@test "pins check rejects a tag-pinned action under a quoted uses key" {
  local workflow
  workflow="$(broken_copy "$WORKFLOW" tests.yml "      - name: Run suite
" "      - \"uses\": actions/setup-python@v5
      - name: Run suite
")"
  assert_check_rejects "not pinned to a full commit SHA: actions/setup-python@v5" pins "$workflow"
}

@test "pins check rejects a SHA pin without a version comment" {
  local workflow
  workflow="$(broken_copy "$WORKFLOW" tests.yml " # v7.0.1" "")"
  assert_check_rejects "no '# v<version>' comment" pins "$workflow"
}

@test "pins check rejects a short SHA" {
  local workflow
  workflow="$(broken_copy "$WORKFLOW" tests.yml \
    "actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1" \
    "actions/checkout@3d3c42e")"
  assert_check_rejects "not pinned to a full commit SHA: actions/checkout@3d3c42e" pins "$workflow"
}
