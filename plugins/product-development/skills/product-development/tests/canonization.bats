#!/usr/bin/env bats

# Tests for the canonization workflow: the ship signal's feature-log entry,
# the five canonization steps, the worked example and its fixture, and the
# boundary with the implementation workflow (no plans in docs/plans/).
# The delta contract and its helper belong to the feature-evolution suite;
# this suite reuses tests/helpers/deltas.py.

SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
PLUGIN_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REPO_ROOT="$(cd "$PLUGIN_ROOT/../.." && pwd)"
REF="$SCRIPT_DIR/references/canonization.md"
DELTAS="$SCRIPT_DIR/tests/helpers/deltas.py"
FIXTURE="$SCRIPT_DIR/tests/fixtures/canonization"
START="$FIXTURE/start/features/availability"
EXPECTED="$FIXTURE/expected/features/availability"
RECONCILED="$FIXTURE/reconciled/working-hours/deltas"
ARCHIVE="$EXPECTED/changes/archive/2027-03-08-working-hours"
SHAPING="$FIXTURE/expected/shaping/availability--travel-time-zones"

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

# Copies the start state into a temp features/ directory.
stage_fixture() {
  WORK="$(mktemp -d)"
  mkdir -p "$WORK/features"
  cp -R "$START" "$WORK/features/availability"
  FEATURE="$WORK/features/availability"
}

# --- The canonization reference ---

@test "canonization reference documents the five steps in order" {
  [ -f "$REF" ]
  local steps
  steps=$(grep -n '^### [1-5]\. ' "$REF" | cut -d: -f2-)
  [ "$steps" = "$(printf '%s\n' \
    '### 1. Coverage check' \
    '### 2. Base check' \
    '### 3. Apply the reconciled deltas' \
    '### 4. Archive the change' \
    '### 5. Write the feature-log entry')" ]
  grep -q "This is a workflow, not a stage" "$REF"
  refute_grep -qi "\bphase\b" "$REF"
}

@test "the coverage check accounts for each unit, approves changes in meaning and reconciles the deltas" {
  local text
  text=$(joined "$REF")
  grep -q "shipped, changed or deferred" <<< "$text"
  grep -q "A change in meaning needs the maintainer's approval" <<< "$text"
  grep -q "Each deferred item becomes a shaping item" <<< "$text"
  grep -q "deferred units are left out, and changed units carry the approved text" <<< "$text"
  grep -q "The ratified deltas stay as they were, for the archive" <<< "$text"
  # File and test evidence belong to the implementation workflow.
  grep -q "delivery-engineering" <<< "$text"
}

@test "the base check runs before applying and again just before the canonization PR merges" {
  local text
  text=$(joined "$REF")
  grep -q "the delta is rebased first, and the maintainer confirms any change in meaning" <<< "$text"
  grep -q "Run it again against the latest feature spec on the default branch just before the canonization PR merges" <<< "$text"
}

@test "applying moves the change's stories and scenarios to the feature root, and archiving sets Canonized" {
  local text
  text=$(joined "$REF")
  grep -q "move the story and scenario files the reconciled deltas list to the feature root" <<< "$text"
  grep -qF 'changes/archive/YYYY-MM-DD-{change}/' <<< "$text"
  grep -q "The ratified deltas keep their payloads" <<< "$text"
  grep -q "The change is now Canonized" <<< "$text"
  grep -qF 'okf-profile.py" index --pending {unconverted} docs/product' <<< "$text"
}

@test "the ship signal is recorded as a Shipped feature-log entry with its evidence" {
  local text
  text=$(joined "$REF")
  grep -q "^## The ship signal" "$REF"
  grep -q "the state survives a restart" <<< "$text"
  grep -qx -- "- \*\*Shipped:\*\* working-hours" "$REF"
  grep -q "^  - Ship signal: " "$REF"
  grep -q "^  - Evidence: " "$REF"
}

@test "the Shipped entry lands on the default branch before canonization starts, and is reused on resume" {
  local text skill board
  text=$(joined "$REF")
  grep -q "Land it on the default branch when the signal fires, before canonization starts" <<< "$text"
  grep -q "If the feature log already has a Shipped entry for the change, reuse it" <<< "$text"
  grep -q "Until it lands, the repository and the board still record the change as Ratified" <<< "$text"
  # The canonization PR carries the Canonized entry only.
  local pr
  pr=$(sed -n '/^## The canonization PR/,/^## Worked example/p' "$REF" | tr -s '\n ' '  ')
  grep -q "the Canonized log entry" <<< "$pr"
  refute_grep -q "Shipped" <<< "$pr"
  skill=$(grep '^| Ship Signal and Canonization |' "$SCRIPT_DIR/SKILL.md")
  [ -n "$skill" ]
  grep -q "lands on the default branch before canonization starts" <<< "$skill"
  grep -q "reuse it" <<< "$skill"
  # The Shipped entry is not a canonization PR output: it lands first, then the PR opens.
  refute_grep -q "entries for Shipped and Canonized" <<< "$skill"
  [[ "$skill" == *"The Shipped entry in the feature log lands on the default branch"*"Opening the canonization PR"* ]]
  board=$(joined "$SCRIPT_DIR/references/board-mapping.md")
  grep -q "the item moves once that entry is on the default branch" <<< "$board"
}

@test "overlapping changes are canonized in the maintainer's recorded order, and a conflict goes to the maintainer" {
  local text
  text=$(joined "$REF")
  refute_grep -q "in the order they shipped" <<< "$text"
  grep -q "in the order the maintainer recorded for them at the overlap check" <<< "$text"
  grep -q "ask the maintainer which order to use" <<< "$text"
  grep -q "Check the recorded order as soon as either of the overlapping changes ships" <<< "$text"
  grep -q "If a change ships while a change ordered before it is still Ratified, ask the maintainer before canonizing the one that shipped" <<< "$text"
}

@test "the coverage check records each scenario's outcome but applies the file as a whole-file unit" {
  local text
  text=$(joined "$REF")
  grep -q "each scenario in each scenario file, with its own outcome" <<< "$text"
  grep -q "the file is still applied as one whole-file unit, its entry carrying only the shipped scenarios" <<< "$text"
  grep -q "if every scenario in the file is deferred, the reconciled deltas drop its entry and the file stays in the archived change" <<< "$text"
}

@test "a deferred requirement keeps its ID as provenance and the follow-up takes the next free ID" {
  local text doc
  text=$(joined "$REF")
  grep -q "keeps its ID in the archive as provenance" <<< "$text"
  grep -q "assigns the next free ID to a deferred addition" <<< "$text"
  grep -q "A deferred modification or removal keeps targeting the existing unit's ID" <<< "$text"
  doc=$(joined "$SHAPING/travel-time-zones.md")
  refute_grep -qi "reserved" <<< "$doc"
  grep -q "FR-04 stays with the archived change as provenance" <<< "$doc"
  grep -q "takes the next free ID" <<< "$doc"
}

@test "the scaffolded templates apply the reconciled deltas and point to the canonization workflow" {
  local agents readme
  agents=$(joined "$SCRIPT_DIR/templates/AGENTS.md.tmpl")
  readme=$(joined "$SCRIPT_DIR/templates/README.md.tmpl")
  for text in "$agents" "$readme"; do
    refute_grep -q "appl[a-z]* its deltas" <<< "$text"
    grep -q "reconciled deltas" <<< "$text"
    grep -qF "references/canonization.md" <<< "$text"
  done
}

@test "archiving keeps the ratified payloads, rebases question links both ways and checks the open-questions index" {
  local archive
  archive=$(sed -n '/^### 4\. Archive the change/,/^### 5\./p' "$REF" | tr -s '\n ' '  ')
  grep -q "The ratified deltas keep their payloads" <<< "$archive"
  grep -q "Links into the change" <<< "$archive"
  grep -q "back-links in the target rows of approved deferrals" <<< "$archive"
  grep -q "Links out of the archived change" <<< "$archive"
  grep -qF 'python3 "<skill-dir>/scripts/open-questions.py" index --pending {unconverted} docs/product' <<< "$archive"
  grep -qF 'python3 "<skill-dir>/scripts/open-questions.py" check --pending {unconverted} docs/product' <<< "$archive"
  grep -qF 'python3 "<skill-dir>/scripts/okf-profile.py" check --pending {unconverted} docs/product' <<< "$archive"
  refute_grep -q "change nothing else" <<< "$archive"
  # The canonization PR carries the regenerated open-questions index too.
  grep -q "the regenerated OKF and open-questions indexes" "$REF"
}

@test "the canonization PR waits for approval and records the accounting" {
  local text
  text=$(joined "$REF")
  grep -q "^## The canonization PR" "$REF"
  grep -q "Opening it waits for the maintainer's approval" <<< "$text"
  grep -q "references/board-mapping.md\|board-mapping.md" <<< "$text"
}

@test "worked example traces a requirement and a scenario through every outcome, with a rebased delta" {
  local example
  example=$(sed -n '/^## Worked example/,$p' "$REF")
  [ -n "$example" ]
  grep -q "FR-03" <<< "$example"
  grep -qF "scenarios/working-hours.feature" <<< "$example"
  grep -q "Shipped entry" <<< "$example"
  grep -q "Changed in meaning" <<< "$example"
  grep -qF "shaping/availability--travel-time-zones/" <<< "$example"
  grep -qF "changes/archive/2027-03-08-working-hours/" <<< "$example"
  grep -q "Canonized:\*\* working-hours" <<< "$example"
  grep -q "Rebased" <<< "$example"
  grep -qF "tests/fixtures/canonization/" <<< "$example"
}

# --- The fixture ---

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

@test "fixture: the feature spec and feature-root stories and scenarios hold no deferred behavior" {
  local root=(
    "$EXPECTED/availability-spec.md"
    "$EXPECTED/free-busy.md"
    "$EXPECTED/stories"
    "$EXPECTED/scenarios"
  )
  # The deferred requirement, story and scenario are about time zones.
  refute_grep -rqiE "time.zone|travel" "${root[@]}"
  [ ! -e "$EXPECTED/stories/US-003-working-hours-while-travelling.md" ]
  refute_grep -q "FR-04" "$EXPECTED/free-busy.md"
  # The ratified meaning of FR-03 did not ship; the approved meaning did.
  refute_grep -rq "outside those hours as busy\|as busy before" "${root[@]}"
  grep -q "outside working hours" "$EXPECTED/free-busy.md"
  grep -q "outside working hours" "$EXPECTED/scenarios/working-hours.feature"
  # The rebased FR-02 keeps the earlier change's sentence.
  grep -q "A tentative event shows as a tentative block." "$EXPECTED/free-busy.md"
  grep -q "the start and end of the member's working day" "$EXPECTED/free-busy.md"
}

@test "fixture: the archive holds the ratified deltas unchanged" {
  local delta
  for delta in "$START"/changes/working-hours/deltas/*.delta.md; do
    local archived="$ARCHIVE/deltas/$(basename "$delta")"
    [ "$(sed 's/^status: stable$/status: deprecated/' "$delta")" = "$(cat "$archived")" ]
    grep -qx "status: deprecated" "$archived"
  done
  # The ratified text, not the reconciled or rebased text.
  grep -q "Others see the time outside those hours as busy." "$ARCHIVE/deltas/free-busy.delta.md"
  grep -q "### FR-04" "$ARCHIVE/deltas/free-busy.delta.md"
  # Deferred files stay with the archived change.
  [ -f "$ARCHIVE/stories/US-003-working-hours-while-travelling.md" ]
  grep -q "Working hours follow a time-zone change" "$ARCHIVE/scenarios/working-hours.feature"
}

@test "a fully shipped whole-file unit changed in meaning or rebased carries its reconciled text, written at the feature root" {
  local text
  text=$(joined "$SCRIPT_DIR/references/changes-and-deltas.md")
  grep -q "\*\*Changed:\*\* the reconciled entry carries the approved file as its text" <<< "$text"
  grep -q "\*\*Rebased:\*\* a revised file whose feature-root version drifted" <<< "$text"
  grep -q "A reconciled entry for a changed, rebased or split file" <<< "$text"
  grep -q "whole-file unit that changed in meaning or was rebased" <<< "$(joined "$REF")"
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

@test "fixture: the reconciled deltas leave out deferred units and carry the approved text" {
  local reconciled="$RECONCILED/free-busy.delta.md"
  refute_grep -q "FR-04\|US-003\|time.zone" "$reconciled"
  grep -q "outside working hours, shown apart from busy blocks" "$reconciled"
  refute_grep -q "as busy\." "$reconciled"
  # The rebased base text is FR-02 as the feature spec holds it.
  grep -q "A tentative event shows as a tentative block." "$reconciled"
}

@test "fixture: the deferred items become a shaping item that amends the feature" {
  local doc="$SHAPING/travel-time-zones.md"
  [ -f "$doc" ]
  grep -qx "type: shaping" "$doc"
  grep -qx "status: draft" "$doc"
  grep -qx "x-amends: availability" "$doc"
  grep -q "FR-04" "$doc"
  grep -q "Working hours follow a time-zone change" "$doc"
  # The deferred story starts from a copy of the archived one.
  local story="stories/US-003-working-hours-while-travelling.md"
  [ "$(sed 's/^status: deprecated$/status: draft/' "$ARCHIVE/$story")" = "$(cat "$SHAPING/$story")" ]
}

@test "fixture: the start log records the ship signal; the expected log appends the Canonized entry" {
  local start="$START/log.md" expected="$EXPECTED/log.md"
  grep -qx -- "- \*\*Shipped:\*\* working-hours" "$start"
  grep -q "^  - Evidence: \[" "$start"
  refute_grep -q "Canonized:\*\* working-hours" "$start"
  [ "$(head -n "$(wc -l < "$start")" "$expected")" = "$(cat "$start")" ]
  local entry
  entry=$(sed -n '/^- \*\*Canonized:\*\* working-hours$/,$p' "$expected")
  grep -qF "  - Change: [working-hours](changes/archive/2027-03-08-working-hours/)" <<< "$entry"
  grep -q "^  - Changed in meaning: FR-03" <<< "$entry"
  grep -q "^  - Deferred: FR-04" <<< "$entry"
  grep -qF 'shaping/availability--travel-time-zones/' <<< "$entry"
  grep -q "^  - Rebased: FR-02" <<< "$entry"
  local dates
  dates=$(sed -n 's/^## \([0-9-]*\)$/\1/p' "$expected")
  [ "$dates" = "$(sort -u <<< "$dates")" ]
}

# --- The skill points to the reference and to the implementation workflow ---

@test "SKILL.md, the contract reference and the methodology link the canonization reference" {
  grep -qF '](references/canonization.md)' "$SCRIPT_DIR/SKILL.md"
  grep -qF '[canonization.md](canonization.md)' "$SCRIPT_DIR/references/changes-and-deltas.md"
  grep -qF '`references/canonization.md`' "$SCRIPT_DIR/docs/METHODOLOGY.md"
  refute_grep -q "comes with #21" "$SCRIPT_DIR/SKILL.md" "$SCRIPT_DIR/references/changes-and-deltas.md" "$SCRIPT_DIR/docs/METHODOLOGY.md"
  grep '^| Ship Signal and Canonization |' "$SCRIPT_DIR/SKILL.md" | grep -qF '| [canonization.md](references/canonization.md) |'
}

@test "the skill writes no implementation plan and keeps execution plans out of Git" {
  # The modernization guide names docs/plans/ as where 0.1.0 committed plans,
  # which it removes; only that one reference may name it.
  local hits rc=0
  hits=$(grep -rl "docs/plans" "$SCRIPT_DIR/SKILL.md" "$SCRIPT_DIR/references" "$SCRIPT_DIR/docs" "$PLUGIN_ROOT/README.md") || rc=$?
  [ "$rc" -le 1 ] || { echo "grep exited $rc" >&2; return 1; }
  hits=$(grep -vxF "$SCRIPT_DIR/references/modernization.md" <<< "$hits" || true)
  [ -z "$hits" ] || { echo "docs/plans named in: $hits" >&2; return 1; }
  refute_grep -rq "Implementation Planning" "$SCRIPT_DIR/SKILL.md" "$SCRIPT_DIR/references" "$SCRIPT_DIR/docs" "$SCRIPT_DIR/templates"
  refute_grep -q "Delegate to \`writing-plans\`" "$SCRIPT_DIR/SKILL.md"
  grep -q "Execution plans stay out of Git" "$SCRIPT_DIR/SKILL.md"
  grep -q "Execution plans stay out of Git" "$SCRIPT_DIR/docs/METHODOLOGY.md"
}

@test "the Implementation workflow points to delivery-engineering or the project's workflow" {
  local text boundary
  text=$(grep '^| Implementation |' "$SCRIPT_DIR/SKILL.md")
  [ -n "$text" ]
  grep -q "^| Implementation | Handoff sent, needs implementation\. |" <<< "$text"
  grep -q "delivery-engineering" <<< "$text"
  grep -q "the project's own" <<< "$text"
  boundary=$(sed -n '/^## Implementation Boundary$/,/^## Stop Conditions$/p' "$SCRIPT_DIR/SKILL.md")
  [ -n "$boundary" ]
  grep -q "uses the PR body as the plan" <<< "$boundary"
  # The skill does not restate the implementation loop.
  refute_grep -qiE "incremental commits|review triage|head SHA|squash" <<< "$text"
  refute_grep -qiE "incremental commits|review triage|head SHA|squash" <<< "$boundary"
  refute_grep -q "writing-plans" <<< "$text"
}

@test "the lifecycle map and workflow selection name Implementation, not Implementation Planning" {
  local route
  route=$(sed -n '/^## Route$/,/^## Implementation Boundary$/p' "$SCRIPT_DIR/SKILL.md")
  [ -n "$route" ]
  grep -q "^| Implementation | .*delivery-engineering" <<< "$route"
  refute_grep -q "Implementation Planning" <<< "$route"
  grep -qE '^\| Implementation \| Handoff sent, needs implementation\. \|' <<< "$route"
  grep -qE '^\| Ship Signal and Canonization \| Ship signal fired for a ratified change, or a shipped change waiting for canonization\. \|' <<< "$route"
}

@test "the README and methodology describe canonization and the Shipped and Canonized states" {
  local readme methodology
  readme=$(joined "$PLUGIN_ROOT/README.md")
  methodology=$(joined "$SCRIPT_DIR/docs/METHODOLOGY.md")
  for text in "$readme" "$methodology"; do
    grep -q "Shipped" <<< "$text"
    grep -q "Canonized" <<< "$text"
    grep -q "canonization" <<< "$text"
    grep -q "ship signal" <<< "$text"
  done
  refute_grep -q "Implementation Planning" "$PLUGIN_ROOT/README.md"
  grep -q "delivery-engineering" <<< "$readme"
}

@test "the repository README hands off at the handoff, not at an implementation plan" {
  refute_grep -q "and the implementation plan\|implementation plan; \`delivery-engineering\` starts there" "$REPO_ROOT/README.md"
  refute_grep -q "ends at an approved implementation plan" "$REPO_ROOT/plugins/delivery-engineering/README.md"
}

@test "the delivery-engineering Scope starts at the handoff and plans in the PR body" {
  local scope
  scope=$(sed -n '/^## Scope$/,/^## Scope boundary$/p' "$REPO_ROOT/plugins/delivery-engineering/README.md" | tr -s '\n ' '  ')
  [ -n "$scope" ]
  refute_grep -q "where a plan is settled" <<< "$scope"
  grep -q "begins at the handoff" <<< "$scope"
  grep -q "pull-request body" <<< "$scope"
}
