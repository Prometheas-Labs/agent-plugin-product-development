#!/usr/bin/env bats

REPO_ROOT="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
WORKFLOW="$REPO_ROOT/.github/workflows/tests.yml"
DEV_DOC="$REPO_ROOT/docs/development.md"
CHECK="$REPO_ROOT/tests/ci-workflow-check.py"

# Importing the checker would otherwise write tests/__pycache__/.
export PYTHONDONTWRITEBYTECODE=1

# Runs one check from tests/ci-workflow-check.py. Optional second and
# third arguments replace the workflow and docs paths.
check() {
  python3 "$CHECK" "$1" --workflow "${2:-$WORKFLOW}" --doc "${3:-$DEV_DOC}"
}

# A placeholder commit SHA for standalone pins fixtures.
SHA=0123456789abcdef0123456789abcdef01234567

# Writes a minimal workflow whose only job has <steps> (YAML lines indented
# for a steps list, the first on line 6) to $BATS_TEST_TMPDIR/steps.yml
# and prints its path.
steps_workflow() {
  local workflow="$BATS_TEST_TMPDIR/steps.yml"
  printf 'on: push\njobs:\n  test:\n    runs-on: ubuntu-latest\n    steps:\n%s\n' "$1" >"$workflow"
  echo "$workflow"
}

# Loads the real workflow with the checker's loader, runs the Python
# statements in <code> on it as the dict `w`, writes the result to
# $BATS_TEST_TMPDIR/tests.yml and prints that path. Fixtures change parsed
# data, not text, so routine edits to the workflow cannot break them. YAML
# comments do not survive, so the pins check needs its own fixtures.
mutated_workflow() {
  python3 - "$CHECK" "$WORKFLOW" "$BATS_TEST_TMPDIR/tests.yml" "$1" <<'PY'
import importlib.util
import sys

import yaml

check_path, source, target, code = sys.argv[1:]
spec = importlib.util.spec_from_file_location("ci_workflow_check", check_path)
checker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(checker)
w = checker.load_workflow(source)
exec(code, {"w": w})
with open(target, "w", encoding="utf-8") as handle:
    yaml.safe_dump(w, handle, sort_keys=False)
print(target)
PY
}

# Prints the suites CI runs as `nix develop -c bats <suite>` lines: the
# guard job's command, then one per matrix suite.
ci_commands() {
  python3 - "$WORKFLOW" <<'PY'
import sys

import yaml

with open(sys.argv[1], encoding="utf-8") as handle:
    workflow = yaml.safe_load(handle)
print(workflow["jobs"]["guard"]["steps"][-1]["run"])
for suite in workflow["jobs"]["bats"]["strategy"]["matrix"]["suite"]:
    print("nix develop -c bats " + suite)
PY
}

# Prints tests/<name>-<n>.bats for the lowest <n> that the workflow and
# docs never mention and that does not exist, so a fixture suite cannot
# collide with a real one.
absent_suite() {
  local n=0
  while grep -qF -- "tests/$1-$n.bats" "$WORKFLOW" "$DEV_DOC" || [ -e "$REPO_ROOT/tests/$1-$n.bats" ]; do
    n=$((n + 1))
  done
  echo "tests/$1-$n.bats"
}

# Writes $BATS_TEST_TMPDIR/development.md with <body> as the whole
# "Running Tests" section and prints its path.
doc_with() {
  local doc="$BATS_TEST_TMPDIR/development.md"
  printf '# Development\n\n## Running Tests\n\n%s\n\n## Repository Structure\n\n```text\nagent-plugins/\n```\n' "$1" >"$doc"
  echo "$doc"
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

@test "workflow matches the expected shape" {
  assert_check_passes shape
}

@test "an unchanged round trip of the workflow passes the shape check" {
  local workflow
  workflow="$(mutated_workflow 'pass')"
  assert_check_passes shape "$workflow"
}

@test "shape check rejects a pull_request branch filter" {
  local workflow
  workflow="$(mutated_workflow 'w["on"]["pull_request"] = {"branches": ["main"]}')"
  assert_check_rejects "on.pull_request: expected None" shape "$workflow"
}

@test "shape check rejects pull_request activity types" {
  local workflow
  workflow="$(mutated_workflow 'w["on"]["pull_request"] = {"types": ["opened"]}')"
  assert_check_rejects "on.pull_request: expected None" shape "$workflow"
}

@test "shape check rejects a push trigger on another branch" {
  local workflow
  workflow="$(mutated_workflow 'w["on"]["push"]["branches"] = ["develop"]')"
  assert_check_rejects "on.push.branches[0]: expected 'main', found 'develop'" shape "$workflow"
}

@test "shape check rejects a push path filter" {
  local workflow
  workflow="$(mutated_workflow 'w["on"]["push"]["paths"] = ["plugins/**"]')"
  assert_check_rejects "on.push.paths: unexpected key" shape "$workflow"
}

@test "shape check rejects a literal true key in place of on" {
  local workflow
  workflow="$(mutated_workflow 'w[True] = w.pop("on")')"
  grep -q '^true:' "$workflow"
  assert_check_rejects "on: missing" shape "$workflow"
}

@test "shape check rejects a duplicate key" {
  local workflow="$BATS_TEST_TMPDIR/tests.yml"
  printf 'name: Tests\nname: Other\n' >"$workflow"
  assert_check_rejects "duplicate key 'name'" shape "$workflow"
}

@test "shape check rejects one concurrency group shared by all pushes to main" {
  local workflow
  workflow="$(mutated_workflow 'w["concurrency"]["group"] = "${{ github.workflow }}-${{ github.ref }}"')"
  assert_check_rejects "concurrency.group: expected" shape "$workflow"
}

@test "shape check rejects an event name compared in another case" {
  local workflow
  workflow="$(mutated_workflow 'w["concurrency"]["group"] = "${{ github.workflow }}-${{ github.event_name == '"'pull_request'"' && github.ref || github.event_name == '"'PUSH'"' && github.ref || github.run_id }}"')"
  assert_check_rejects "concurrency.group: expected" shape "$workflow"
}

@test "shape check rejects pull request runs that do not cancel" {
  local workflow
  workflow="$(mutated_workflow 'w["concurrency"]["cancel-in-progress"] = False')"
  assert_check_rejects "concurrency.cancel-in-progress: expected" shape "$workflow"
}

@test "shape check rejects a workflow without the guard job" {
  local workflow
  workflow="$(mutated_workflow 'del w["jobs"]["guard"]')"
  assert_check_rejects "jobs.guard: missing" shape "$workflow"
}

@test "shape check rejects a guard job that runs another suite" {
  local workflow
  workflow="$(mutated_workflow 'w["jobs"]["guard"]["steps"][-1]["run"] = "nix develop -c bats tests/marketplace-package.bats"')"
  assert_check_rejects "jobs.guard.steps[2].run: expected" shape "$workflow"
}

@test "shape check rejects continue-on-error on the guard job" {
  local workflow
  workflow="$(mutated_workflow 'w["jobs"]["guard"]["continue-on-error"] = True')"
  assert_check_rejects "jobs.guard.continue-on-error: unexpected key" shape "$workflow"
}

@test "shape check rejects a suite dropped by matrix.exclude" {
  local workflow
  workflow="$(mutated_workflow 'w["jobs"]["bats"]["strategy"]["matrix"]["exclude"] = [{"suite": "tests/marketplace-package.bats"}]')"
  assert_check_rejects "jobs.bats.strategy.matrix.exclude: unexpected key" shape "$workflow"
}

@test "shape check rejects fail-fast" {
  local workflow
  workflow="$(mutated_workflow 'w["jobs"]["bats"]["strategy"]["fail-fast"] = True')"
  assert_check_rejects "jobs.bats.strategy.fail-fast: expected False, found True" shape "$workflow"
}

@test "shape check rejects continue-on-error on the suite job" {
  local workflow
  workflow="$(mutated_workflow 'w["jobs"]["bats"]["continue-on-error"] = True')"
  assert_check_rejects "jobs.bats.continue-on-error: unexpected key" shape "$workflow"
}

@test "shape check rejects continue-on-error on the run step" {
  local workflow
  workflow="$(mutated_workflow 'w["jobs"]["bats"]["steps"][-1]["continue-on-error"] = True')"
  assert_check_rejects "jobs.bats.steps[2].continue-on-error: unexpected key" shape "$workflow"
}

@test "shape check rejects a hardcoded suite path in the run step" {
  local workflow
  workflow="$(mutated_workflow 'w["jobs"]["bats"]["steps"][-1]["run"] = "nix develop -c bats tests/ci-workflow.bats"')"
  assert_check_rejects "jobs.bats.steps[2].run: expected" shape "$workflow"
}

@test "shape check rejects a run step that swallows failures" {
  local workflow
  workflow="$(mutated_workflow 'w["jobs"]["bats"]["steps"][-1]["run"] += " || true"')"
  assert_check_rejects "jobs.bats.steps[2].run: expected" shape "$workflow"
}

@test "shape check rejects a step-level SUITE override of a job-level binding" {
  local workflow
  workflow="$(mutated_workflow '
job = w["jobs"]["bats"]
job["env"] = {"SUITE": "${{ matrix.suite }}"}
job["steps"][-1]["env"] = {"SUITE": "tests/ci-workflow.bats"}
')"
  assert_check_rejects "jobs.bats.steps[2].env.SUITE: expected" shape "$workflow"
}

@test "shape check rejects a workflow-level env" {
  local workflow
  workflow="$(mutated_workflow 'w["env"] = {"SUITE": "tests/ci-workflow.bats"}')"
  assert_check_rejects "env: unexpected key" shape "$workflow"
}

@test "shape check rejects an extra step" {
  local workflow
  workflow="$(mutated_workflow 'w["jobs"]["bats"]["steps"].append({"run": "true"})')"
  assert_check_rejects "jobs.bats.steps: expected 3 items" shape "$workflow"
}

@test "shape check rejects wider permissions" {
  local workflow
  workflow="$(mutated_workflow 'w["permissions"]["contents"] = "write"')"
  assert_check_rejects "permissions.contents: expected 'read', found 'write'" shape "$workflow"
}

@test "shape check rejects a tag-pinned action" {
  local workflow
  workflow="$(mutated_workflow 'w["jobs"]["bats"]["steps"][0]["uses"] = "actions/checkout@v7"')"
  assert_check_rejects "jobs.bats.steps[0].uses: expected actions/checkout@<full commit SHA>" shape "$workflow"
}

@test "workflow runs exactly the suites listed in docs/development.md" {
  assert_check_passes suites
}

@test "suites check passes on a docs block built from the CI suites" {
  local doc
  doc="$(doc_with "$(printf '```bash\n%s\ngit diff --check\n```' "$(ci_commands)")")"
  assert_check_passes suites "$WORKFLOW" "$doc"
}

@test "suites check reads a tilde-fenced docs block" {
  local doc
  doc="$(doc_with "$(printf '~~~bash\n%s\n~~~' "$(ci_commands)")")"
  assert_check_passes suites "$WORKFLOW" "$doc"
}

@test "suites check rejects a second backtick-fenced block" {
  local doc
  doc="$(doc_with "$(printf '```bash\n%s\n```\n\n```bash\nnix develop -c bats tests/not-in-ci.bats\n```' "$(ci_commands)")")"
  assert_check_rejects "exactly one code block, found 2" suites "$WORKFLOW" "$doc"
}

@test "suites check rejects a second tilde-fenced block" {
  local doc
  doc="$(doc_with "$(printf '```bash\n%s\n```\n\n~~~bash\nnix develop -c bats tests/not-in-ci.bats\n~~~' "$(ci_commands)")")"
  assert_check_rejects "exactly one code block, found 2" suites "$WORKFLOW" "$doc"
}

@test "suites check rejects a second block in a subsection" {
  local doc
  doc="$(doc_with "$(printf '```bash\n%s\n```\n\n### More\n\n```bash\nnix develop -c bats tests/not-in-ci.bats\n```' "$(ci_commands)")")"
  assert_check_rejects "exactly one code block, found 2" suites "$WORKFLOW" "$doc"
}

@test "suites check closes a fence only with the same delimiter" {
  local doc
  doc="$(doc_with "$(printf '~~~bash\n%s\n```\nnix develop -c bats tests/not-in-ci.bats\n~~~' "$(ci_commands)")")"
  assert_check_rejects "unrecognized command in Running Tests: '\`\`\`'" suites "$WORKFLOW" "$doc"
}

@test "suites check rejects an unclosed fence" {
  local doc
  doc="$(doc_with "$(printf '~~~bash\n%s' "$(ci_commands)")")"
  assert_check_rejects "unclosed code fence" suites "$WORKFLOW" "$doc"
}

@test "suites check rejects a documented suite missing from the matrix" {
  local suite doc
  suite="$(absent_suite missing)"
  doc="$(doc_with "$(printf '```bash\n%s\nnix develop -c bats %s\n```' "$(ci_commands)" "$suite")")"
  assert_check_rejects "in docs but not run by the workflow: $suite" \
    suites "$WORKFLOW" "$doc"
}

@test "suites check rejects a documented suite that does not exist" {
  local suite doc
  suite="$(absent_suite missing)"
  doc="$(doc_with "$(printf '```bash\n%s\nnix develop -c bats %s\n```' "$(ci_commands)" "$suite")")"
  assert_check_rejects "not a .bats file or a directory holding .bats files: $suite" \
    suites "$WORKFLOW" "$doc"
}

@test "suites check reads indented suite lines in the docs block" {
  local suite doc
  suite="$(absent_suite indented)"
  doc="$(doc_with "$(printf '```bash\n%s\n  nix develop -c bats %s\n```' "$(ci_commands)" "$suite")")"
  assert_check_rejects "in docs but not run by the workflow: $suite" \
    suites "$WORKFLOW" "$doc"
}

@test "suites check rejects an unrecognized command in the docs block" {
  local doc
  doc="$(doc_with "$(printf '```bash\n%s\nnix develop --command bats tests/other.bats\n```' "$(ci_commands)")")"
  assert_check_rejects "unrecognized command in Running Tests: 'nix develop --command bats tests/other.bats'" \
    suites "$WORKFLOW" "$doc"
}

@test "suites check rejects a matrix suite missing from docs" {
  local suite workflow
  suite="$(absent_suite undocumented)"
  workflow="$(mutated_workflow "w['jobs']['bats']['strategy']['matrix']['suite'].append('$suite')")"
  assert_check_rejects "run by the workflow but not in docs: $suite" \
    suites "$workflow"
}

@test "suites check rejects an option-like path in the docs block" {
  local doc
  doc="$(doc_with "$(printf '```bash\n%s\nnix develop -c bats --tap\n```' "$(ci_commands)")")"
  assert_check_rejects "suite path starts with '-': --tap" suites "$WORKFLOW" "$doc"
}

@test "suites check rejects an option-like path in the matrix" {
  local workflow
  workflow="$(mutated_workflow 'w["jobs"]["bats"]["strategy"]["matrix"]["suite"].append("--tap")')"
  assert_check_rejects "suite path starts with '-': --tap" suites "$workflow"
}

@test "suites check rejects an absolute suite path" {
  local doc
  doc="$(doc_with "$(printf '```bash\n%s\nnix develop -c bats %s\n```' "$(ci_commands)" "$REPO_ROOT/tests/ci-workflow.bats")")"
  assert_check_rejects "suite path is not repository-relative: $REPO_ROOT/tests/ci-workflow.bats" \
    suites "$WORKFLOW" "$doc"
}

@test "suites check rejects a suite path outside the repository" {
  local doc
  doc="$(doc_with "$(printf '```bash\n%s\nnix develop -c bats ../tests/ci-workflow.bats\n```' "$(ci_commands)")")"
  assert_check_rejects "suite path is not repository-relative: ../tests/ci-workflow.bats" \
    suites "$WORKFLOW" "$doc"
}

@test "suites check rejects a suite path that is not a .bats file" {
  local doc
  doc="$(doc_with "$(printf '```bash\n%s\nnix develop -c bats docs/development.md\n```' "$(ci_commands)")")"
  assert_check_rejects "not a .bats file or a directory holding .bats files: docs/development.md" \
    suites "$WORKFLOW" "$doc"
}

@test "suites check rejects a directory with no .bats file directly inside" {
  local doc
  [ -z "$(compgen -G "$REPO_ROOT/docs/*.bats")" ]
  doc="$(doc_with "$(printf '```bash\n%s\nnix develop -c bats docs\n```' "$(ci_commands)")")"
  assert_check_rejects "not a .bats file or a directory holding .bats files: docs" \
    suites "$WORKFLOW" "$doc"
}

@test "suites check rejects a documented guard suite with no guard job" {
  local workflow
  workflow="$(mutated_workflow 'del w["jobs"]["guard"]')"
  assert_check_rejects "in docs but not run by the workflow: tests/ci-workflow.bats" \
    suites "$workflow"
}

@test "suites check rejects the guard suite also listed in the matrix" {
  local workflow
  workflow="$(mutated_workflow 'w["jobs"]["bats"]["strategy"]["matrix"]["suite"].append("tests/ci-workflow.bats")')"
  assert_check_rejects "run twice by the workflow: tests/ci-workflow.bats" \
    suites "$workflow"
}

@test "suites check fails when docs have no Running Tests section" {
  local doc="$BATS_TEST_TMPDIR/development.md"
  printf '# Development\n\n## Tests\n\n```bash\nnix develop -c bats tests/ci-workflow.bats\n```\n' >"$doc"
  assert_check_rejects "no '## Running Tests' section" suites "$WORKFLOW" "$doc"
}

@test "third-party actions are pinned to full commit SHAs with a version comment" {
  assert_check_passes pins
}

@test "pins check passes a pinned action with a version comment" {
  local workflow
  workflow="$(steps_workflow "      - uses: actions/checkout@$SHA # v1.2.3")"
  assert_check_passes pins "$workflow"
}

@test "pins check rejects a tag-pinned action in a flow-style step" {
  local workflow
  workflow="$(steps_workflow "      - {uses: actions/setup-python@v5}")"
  assert_check_rejects "not pinned to a full commit SHA: actions/setup-python@v5" pins "$workflow"
}

@test "pins check rejects a tag-pinned action under a quoted uses key" {
  local workflow
  workflow="$(steps_workflow "      - \"uses\": actions/setup-python@v5")"
  assert_check_rejects "not pinned to a full commit SHA: actions/setup-python@v5" pins "$workflow"
}

@test "pins check rejects a SHA pin without a version comment" {
  local workflow
  workflow="$(steps_workflow "      - uses: actions/checkout@$SHA")"
  assert_check_rejects "line 6: no '# v<version>' comment after actions/checkout@$SHA" pins "$workflow"
}

@test "pins check rejects a version comment borrowed from another line" {
  local workflow
  workflow="$(steps_workflow "      - uses: actions/checkout@$SHA # v1.2.3
      - uses: actions/checkout@$SHA")"
  assert_check_rejects "line 7: no '# v<version>' comment after actions/checkout@$SHA" pins "$workflow"
}

@test "pins check rejects a version comment on the next line" {
  local workflow
  workflow="$(steps_workflow "      - uses: actions/checkout@$SHA
        # v1.2.3")"
  assert_check_rejects "line 6: no '# v<version>' comment" pins "$workflow"
}

@test "pins check rejects a short SHA" {
  local workflow
  workflow="$(steps_workflow "      - uses: actions/checkout@3d3c42e # v1.2.3")"
  assert_check_rejects "not pinned to a full commit SHA: actions/checkout@3d3c42e" pins "$workflow"
}

@test "pins check allows a local action" {
  local workflow
  workflow="$(steps_workflow "      - uses: actions/checkout@$SHA # v1.2.3
      - uses: ./.github/actions/setup")"
  assert_check_passes pins "$workflow"
}
