#!/usr/bin/env bats

# Tests for the lifecycle review and handoff workflows: ratification, the
# promotion-review checklist, open-question triage, the implementation
# handoff, downstream comments, tech decisions and compliance research.
# The handoff fixture runs the send condition with scripts/open-questions.py.

SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../../.." && pwd)"
PLUGIN_ROOT="$REPO_ROOT/plugins/product-development"
REFS="$SCRIPT_DIR/references"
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

# Prints one `##` section of a file, from its heading to the next `##`
# outside a code fence.
section() {
  awk -v h="## $2" '
    $0 == h {on=1; print; next}
    on && /^(```|~~~)/ {fence = !fence}
    on && !fence && /^## / {exit}
    on {print}' "$1"
}

# Prints each paragraph or list item in the given files that tells an agent
# to write to GitHub (post, file an issue, open or create a PR or issue)
# without a gate on the maintainer's approval, and exits 1 if there is any.
# Each write is checked on its own, within its clause. A clause ends at a
# sentence end, a semicolon, or before "but", ", then" or ", and". A write its clause
# prohibits ("Never post") is not one. Any other write needs a gate in its
# clause: "approval" or "approves", not negated ("without approval").
# "Approved" alone, as in "the approved design", is not a gate.
ungated_writes() {
  python3 - "$@" <<'PY'
import re, sys
from pathlib import Path
verb = re.compile(
    r"\b(?:posts?|posted|posting)\b(?![-\w])"
    r"|\bfil(?:e|es|ed|ing)\b (?:an?|the|its) (?:[\w`{}-]+ )?issue"
    r"|\b(?:open|opens|opened|opening|create|creates|created|creating|raise|raises|raised|raising"
    r"|submit|submits|submitted|submitting)\b"
    r" (?:an?|the|its) (?:[\w`{}-]+ ){0,2}(?:PRs?|pull requests?|issues?)\b",
    re.I)
gate = re.compile(r"\bapproval\b|\bapproves?\b|\bapproved by\b", re.I)
negation = re.compile(r"\b(?:never|not|don't|doesn't|no)\b", re.I)
gate_negation = re.compile(r"\b(?:without|never|not|no)\b(?:\W+\S+){0,3}\W*$", re.I)
clause_end = re.compile(r";|,?\s+(?=but\b)|,\s+(?=(?:and\s+)?then\b)|,\s+(?=and\b)", re.I)

def gated(clause):
    return any(not gate_negation.search(clause[:g.start()]) for g in gate.finditer(clause))

def ungated(clause):
    for m in verb.finditer(clause):
        if not negation.search(clause[:m.start()]) and not gated(clause):
            return True
    return False

bad = []
for name in sys.argv[1:]:
    for para in re.split(r"\n\s*\n", Path(name).read_text()):
        for unit in re.split(r"\n(?=\s*(?:[-*]|\d+\.) )", para):
            sentences = re.split(r"(?<=[.!?])\s+", unit)
            if any(ungated(c) for st in sentences for c in clause_end.split(st)):
                bad.append(f"{name}: {unit.strip()[:120]}")
print("\n".join(bad))
sys.exit(1 if bad else 0)
PY
}

# Removes the table row that starts with the given question anchor.
drop_row() {
  local file="$1" anchor="$2"
  grep -vF "<a name=\"$anchor\"></a>" "$file" > "$file.tmp"
  mv "$file.tmp" "$file"
}

# --- SKILL.md links every workflow reference ---

@test "SKILL.md links a reference file for each lifecycle review and handoff workflow" {
  for ref in ratification promotion-review open-question-triage implementation-handoff \
      downstream-comments tech-decisions compliance-research; do
    [ -f "$REFS/$ref.md" ] || { echo "missing references/$ref.md" >&2; return 1; }
    grep -qF "](references/$ref.md)" "$SCRIPT_DIR/SKILL.md" || { echo "SKILL.md does not link $ref" >&2; return 1; }
    head -3 "$REFS/$ref.md" | grep -q "^Load this reference when" || { echo "$ref.md has no load line" >&2; return 1; }
    grep -qF "[CONTEXT.md](../CONTEXT.md)" "$REFS/$ref.md" || { echo "$ref.md does not cite the glossary" >&2; return 1; }
  done
}

@test "the gate transition and canonization-named references are gone" {
  [ ! -e "$REFS/gate-transition.md" ]
  [ ! -e "$REFS/tech-decision-canonization.md" ]
  refute_grep -rqi "tech-decision canonization\|tech-decision-canonization\|canoniz[a-z]* (a|the) tech" \
    "$SCRIPT_DIR/SKILL.md" "$REFS" "$SCRIPT_DIR/docs" "$SCRIPT_DIR/templates" "$PLUGIN_ROOT/agents" "$PLUGIN_ROOT/README.md"
}

# --- Ratification ---

@test "ratification prepares the promotion PR with the overlap and design-level checks" {
  local text
  text=$(joined "$REFS/ratification.md")
  grep -q "overlap check" <<< "$text"
  grep -qF 'python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product {feature}/{change} --level design' <<< "$text"
  grep -q "reports anything else that is still open" <<< "$text"
  grep -qF 'python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product {feature}/{change} --level release' <<< "$text"
  grep -q "references/changes-and-deltas.md\|changes-and-deltas.md" <<< "$text"
  grep -q "open-questions.md" <<< "$text"
}

@test "the promotion PR opens only once the approved change is in shaping/ on the default branch" {
  local skill promotion prep model
  skill=$(grep '^| Promotion |' "$SCRIPT_DIR/SKILL.md")
  grep -qF 'Evidence, in the PR body: the change on the default branch in `shaping/` first' <<< "$skill"
  prep=$(sed -n '/^## 1\. Prepare the promotion PR$/,/^## 2\./p' "$REFS/ratification.md" | tr -s '\n ' '  ')
  grep -qF 'The approved change must already be on the default branch in `shaping/{feature}--{change}/`' <<< "$prep"
  grep -q "in a PR of its own that the maintainer approves opening" <<< "$prep"
  # The prerequisite comes before the step that opens the promotion PR.
  [[ "$prep" == *"**Shaping on the default branch.**"*"open a promotion PR that moves"* ]]
  grep -qF '**Shaping on the default branch.**' <<< "$prep"
  [[ "$prep" == *"**Shaping on the default branch.**"*"**Collision check.**"* ]]
  grep -q "the move from \`shaping/\` to \`features/\`" <<< "$prep"
  model=$(joined "$REFS/board-mapping.md")
  grep -qF 'opens only once the change is in `shaping/` on the default branch ([ratification.md](ratification.md#1-prepare-the-promotion-pr))' <<< "$model"
}

@test "ratification runs both checks again against the PR's final head and the current features tree" {
  local text
  text=$(joined "$REFS/ratification.md")
  grep -q "Run both checks again" <<< "$text"
  grep -q "the PR's final head" <<< "$text"
  grep -qF 'the current `features/` tree' <<< "$text"
  grep -q "Merging the promotion PR ratifies the change" <<< "$text"
}

@test "ratification has no status edits or changelog entries; history goes in the feature log" {
  local text
  text=$(joined "$REFS/ratification.md")
  grep -q "No status edits and no changelog entries" <<< "$text"
  grep -qi "a change's state comes from its path" <<< "$text"
  grep -qF 'Ratified entry in the feature log (`log.md`)' <<< "$text"
  grep -q "drafts the handoff" <<< "$text"
}

@test "the promotion workflow in SKILL.md links the ratification reference and the checklist" {
  local promotion
  promotion=$(grep '^| Promotion |' "$SCRIPT_DIR/SKILL.md")
  grep -qF '](references/ratification.md)' <<< "$promotion"
  grep -qF '](references/promotion-review.md)' <<< "$promotion"
}

# --- Promotion-review checklist ---

@test "the promotion-review checklist knows shaping documents, deltas, facet specs and overlap" {
  local text
  text=$(joined "$REFS/promotion-review.md")
  grep -qi "shaping content is not treated as binding" <<< "$text"
  grep -q "targets a real spec unit" <<< "$text"
  grep -q "recorded base text" <<< "$text"
  grep -q "does not duplicate an existing feature" <<< "$text"
  grep -q "does not silently expand" <<< "$text"
  grep -q "facet spec" <<< "$text"
  grep -q "overlap report" <<< "$text"
}

@test "the promotion-review checklist permits regenerated OKF indexes and a split's lineage entry" {
  local text prep
  text=$(joined "$REFS/promotion-review.md")
  grep -qF "the generated OKF indexes (\`index.md\`)" <<< "$text"
  grep -qF "the Feature split entry in the lineage log, \`features/log.md\`" <<< "$text"
  grep -q "regenerated before this review" <<< "$text"
  # Ratification regenerates both indexes before the promotion review runs.
  prep=$(sed -n '/^## 1. Prepare the promotion PR/,/^Before you open the PR/p' "$REFS/ratification.md")
  grep -q '^5\. \*\*Indexes\.\*\*' <<< "$prep"
  grep -q '^6\. \*\*Promotion review\.\*\*' <<< "$prep"
  grep -qF 'okf-profile.py" index --pending {unconverted} docs/product' <<< "$prep"
}

@test "the promotion-review checklist checks terminology against the skill's glossary" {
  local text
  text=$(joined "$REFS/promotion-review.md")
  grep -qF '`CONTEXT.md`' <<< "$text"
  grep -q "_Avoid_" <<< "$text"
  grep -qF "docs/product/CONTEXT.md" <<< "$text"
}

@test "promotion review and implementation review check different things" {
  local review handoff
  review=$(joined "$REFS/promotion-review.md")
  handoff=$(joined "$REFS/implementation-handoff.md")
  for text in "$review" "$handoff"; do
    grep -q "Promotion review checks design authority, delta validity and overlap" <<< "$text"
    grep -q "Implementation review checks the code against the handoff" <<< "$text"
  done
}

@test "the spec-reviewer agent uses the promotion-review checklist and stays a thin wrapper" {
  local agent="$PLUGIN_ROOT/agents/shared/spec-reviewer.md"
  grep -qF "skills/product-development/references/promotion-review.md" "$agent"
  [ "$(wc -l < "$agent")" -le 20 ]
}

@test "findings carry severity labels and file and line citations" {
  local text
  text=$(joined "$REFS/promotion-review.md")
  for label in BLOCKER "MATERIAL RISK" NON-BLOCKING; do
    grep -q "$label" <<< "$text" || { echo "missing $label" >&2; return 1; }
  done
  grep -q "file and line" <<< "$text"
}

# --- Open-question triage ---

@test "triage works one question at a time and classifies by blocking level" {
  local text
  text=$(joined "$REFS/open-question-triage.md")
  grep -q "one question at a time" <<< "$text"
  for level in '`design`' '`implementation`' '`release`' '`none yet`'; do
    grep -qF "$level" <<< "$text" || { echo "triage misses $level" >&2; return 1; }
  done
  grep -q "blocks ratification" <<< "$text"
  grep -q "blocks the handoff" <<< "$text"
  grep -q "blocks the ship decision" <<< "$text"
  grep -qF "](open-questions.md)" <<< "$text"
}

@test "triage records each deferral with a target and the maintainer's approval" {
  local text
  text=$(joined "$REFS/open-question-triage.md")
  grep -qi "a deferral is recorded, needs maintainer approval, and names where the question went" <<< "$text"
  grep -q "Deferred to" <<< "$text"
  grep -q "Approval" <<< "$text"
  grep -qF 'python3 "<skill-dir>/scripts/open-questions.py" index docs/product' <<< "$text"
}

@test "triage leaves the register and the levels to the open-questions reference" {
  grep -q "owns the register and the levels" <<< "$(joined "$REFS/open-question-triage.md")"
}

# --- Implementation handoff ---

@test "the handoff lists its contents" {
  local text
  text=$(joined "$REFS/implementation-handoff.md")
  grep -q "its PRD, TRD and deltas" <<< "$text"
  grep -q "its stories and scenarios" <<< "$text"
  grep -q "the affected feature spec" <<< "$text"
  grep -q "the foundation documents" <<< "$text"
  grep -q "the project's ship signal" <<< "$text"
  grep -q "open release-level questions" <<< "$text"
}

@test "the handoff is drafted at ratification and sent once no implementation-level question is open" {
  local text
  text=$(joined "$REFS/implementation-handoff.md")
  grep -q "drafted at ratification" <<< "$text"
  grep -q "sent once no implementation-level question remains open" <<< "$text"
  grep -qF 'python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product {feature}/{change} --level implementation' <<< "$text"
}

@test "the handoff carries the release check to whoever fires the ship signal" {
  local text
  text=$(joined "$REFS/implementation-handoff.md")
  grep -q "Whoever fires the ship signal runs the release check first" <<< "$text"
  grep -q "the implementation workflow runs it before that merge" <<< "$text"
}

@test "the handoff carries both release checks when a delivery-plan step fires the ship signal" {
  local text template ship
  text=$(joined "$REFS/implementation-handoff.md")
  grep -q "When a delivery-plan step fires the ship signal, the handoff carries both checks, the change's and the step's" <<< "$text"
  template=$(section "$REFS/implementation-handoff.md" "Template")
  ship=$(sed -n '/^## Ship signal$/,$p' <<< "$template" | tr -s '\n ' '  ')
  grep -qF 'blocking docs/product {feature}/{change} --level release' <<< "$ship"
  grep -qF 'blocking docs/product roadmap.md#<step> --level release' <<< "$ship"
  grep -q "run both checks" <<< "$ship"
  # The step comes from the ship signal the handoff names.
  grep -qF '<If a delivery-plan step fires the ship signal: roadmap.md#<step>' <<< "$ship"
}

@test "the handoff template links the rules for a check run while modernization is in progress" {
  local ship
  ship=$(sed -n '/^## Ship signal$/,$p' <<< "$(section "$REFS/implementation-handoff.md" "Template")" | tr -s '\n ' '  ')
  grep -qF -- 'one `--pending` for each feature folder written with 0.1.0' <<< "$ship"
  grep -q "the maintainer reads the 0.1.0 question tables in those folders by hand" <<< "$ship"
  grep -qF '`references/open-questions.md#while-modernization-is-in-progress`' <<< "$ship"
  grep -qF '## While modernization is in progress' "$REFS/open-questions.md"
}

@test "the handoff stops at the boundary and leaves implementation to its own workflow" {
  local text
  text=$(joined "$REFS/implementation-handoff.md")
  grep -q "does not prescribe how implementation runs" <<< "$text"
  grep -q "execution plans stay out of Git" <<< "$text"
  grep -q "delivery-engineering" <<< "$text"
  grep -q "That is a different handoff" <<< "$text"
}

@test "the handoff has an example for a feature's first change" {
  local example
  example=$(section "$REFS/implementation-handoff.md" "Example: a feature's first change")
  [ -n "$example" ]
  grep -q "no shipped spec yet" <<< "$example"
  grep -q "the change's deltas describe the spec to be" <<< "$(tr -s '\n ' '  ' <<< "$example")"
  grep -qF "$CHANGE" <<< "$example"
}

@test "SKILL.md has a Handoff workflow between Promotion and Implementation" {
  local skill="$SCRIPT_DIR/SKILL.md" promotion handoff planning
  promotion=$(grep -n "^| Promotion |" "$skill" | cut -d: -f1)
  handoff=$(grep -n "^| Handoff |" "$skill" | cut -d: -f1)
  planning=$(grep -n "^| Implementation |" "$skill" | cut -d: -f1)
  [ -n "$promotion" ]
  [ -n "$handoff" ]
  [ -n "$planning" ]
  [ "$promotion" -lt "$handoff" ]
  [ "$handoff" -lt "$planning" ]
  local text
  text=$(grep '^| Handoff |' "$skill")
  grep -qF '| [implementation-handoff.md](references/implementation-handoff.md) |' <<< "$text"
  grep -qF -- "--level implementation" <<< "$text"
  # The gate column opens with the gate.
  grep -q '^| Handoff | [^|]* | Do not start implementation until the handoff has been sent' <<< "$text"
}

@test "workflow selection routes by approved inputs and sends unfinished artifacts back to their own workflow" {
  local skill="$SCRIPT_DIR/SKILL.md"
  grep -qF '| Requirements | The design is approved; or a PRD, TRD or delta is drafted, not yet approved, or the deltas are missing: finish them and their approval. ' "$skill"
  grep -qF '| User Stories | Needs the PRD, TRD and deltas approved. No stories yet; or stories drafted, not yet approved, or without acceptance criteria: finish them. |' "$skill"
  grep -qF '| BDD Scenarios | Stories approved, with acceptance criteria defined, no scenarios yet; or scenarios drafted, not yet approved: finish their review and approval. |' "$skill"
  # Approved scenarios route to Promotion only, not back to BDD.
  grep -qF '| Promotion | Approved change in `shaping/` (PRD, TRD, stories and scenarios all approved), not yet ratified' "$skill"
  refute_grep -q '^| BDD Scenarios | [^|]*scenarios approved' "$skill"
  refute_grep -qF '| PRD exists, needs decomposition |' "$skill"
  refute_grep -qF '| Stories exist, needs testable criteria |' "$skill"
  # Clear requirements still get an approved shaping design before Requirements.
  grep -q '^| Discovery and Design | [^|]*clear requirements need documentation\. | The design is approved before Requirements: the change.s shaping document' "$skill"
  refute_grep -qF '| Requirements after Foundation Gate |' "$skill"
  grep -q 'Clear requirements may skip brainstorming only after the Foundation Gate passes, never the approved shaping document' "$skill"
  # One route: no workflow keeps a separate trigger that could disagree with its row.
  refute_grep -q '^\*\*Trigger:\*\*' "$skill"
}

@test "setup on a 0.1.0 upgrade generates indexes and defers the profile check to modernization's setup" {
  local text
  text=$(sed -n '/^## Post-initialization$/,/^## /p' "$SCRIPT_DIR/references/initialization.md" | tr -s '\n ' '  ')
  grep -q 'On a project upgrading from 0.1.0, run only `index` here' <<< "$text"
  grep -qF '](modernization.md#how-it-runs)' <<< "$text"
  grep -q 'one `--pending` for each feature folder not yet converted' <<< "$text"
  grep -q 'regenerate the indexes and then run the check' <<< "$text"
}

@test "the lifecycle map and workflow selection place the handoff before implementation" {
  local skill="$SCRIPT_DIR/SKILL.md" map
  map=$(sed -n '/^## Route$/,/^## Implementation Boundary$/p' "$skill")
  local promotion handoff planning
  promotion=$(grep -n "^| Promotion |" <<< "$map" | cut -d: -f1)
  handoff=$(grep -n "^| Handoff |" <<< "$map" | cut -d: -f1)
  planning=$(grep -n "^| Implementation |" <<< "$map" | cut -d: -f1)
  [ -n "$promotion" ]
  [ -n "$handoff" ]
  [ -n "$planning" ]
  [ "$promotion" -lt "$handoff" ]
  [ "$handoff" -lt "$planning" ]
  grep -qE '^\| Handoff \| Ratified change in `features/\{feature\}/changes/`, handoff not sent\. \|' "$skill"
  grep -qE '^\| Implementation \| Handoff sent, needs implementation\. \|' "$skill"
}

# --- Downstream comments ---

@test "downstream comments are drafted, and posting waits for maintainer approval" {
  local text
  text=$(joined "$REFS/downstream-comments.md")
  grep -q "drafts" <<< "$text"
  grep -q "Posting waits for the maintainer's approval" <<< "$text"
  grep -q "Revisit" <<< "$text"
  grep -q "Affected consumers" <<< "$text"
}

# --- Tech decisions ---

@test "tech decisions land in the change's TRD, with an ADR when consequential" {
  local text
  text=$(joined "$REFS/tech-decisions.md")
  grep -q "The decision lands in the change's TRD, with an ADR when it is consequential" <<< "$text"
  grep -q "alternatives" <<< "$text"
  grep -q "maintainer approves" <<< "$text"
  grep -q "proof metrics" <<< "$text"
  refute_grep -qi "canoniz" <<< "$(grep '^#' "$REFS/tech-decisions.md")"
}

# --- Compliance research ---

@test "compliance research cites primary sources where its claims land and avoids overclaims" {
  local text
  text=$(joined "$REFS/compliance-research.md")
  grep -q "primary sources" <<< "$text"
  grep -q "Claims that land in a spec, TRD or ADR cite primary sources there" <<< "$text"
  grep -qi "certification" <<< "$text"
  grep -qi "legal sufficiency" <<< "$text"
  grep -q "downstream" <<< "$text"
}

# --- GitHub writes wait for approval ---

@test "SKILL.md states that every GitHub write waits for the maintainer's approval" {
  local text
  text=$(joined "$SCRIPT_DIR/SKILL.md")
  grep -q "^.*## GitHub Writes" "$SCRIPT_DIR/SKILL.md"
  grep -q "Every write to GitHub waits for the maintainer's approval" <<< "$text"
  for act in "filing the implementation issue" "posting downstream comments" "moving board cards"; do
    grep -qi "$act" <<< "$text" || { echo "GitHub writes rule misses $act" >&2; return 1; }
  done
}

@test "GitHub writes check: an ungated write beside the word \"approved\" fails" {
  printf '%s\n' "Open a promotion PR once the design is approved." > "$WORK/doc.md"
  run ungated_writes "$WORK/doc.md"
  [ "$status" -eq 1 ]
  [[ "$output" == *"Open a promotion PR"* ]]
}

@test "GitHub writes check: \"create a PR\" is a write" {
  printf '%s\n' "Create a PR that moves the change into features/." > "$WORK/doc.md"
  run ungated_writes "$WORK/doc.md"
  [ "$status" -eq 1 ]
  printf '%s\n' "- Draft the summary." "- Then create the implementation issue." > "$WORK/list.md"
  run ungated_writes "$WORK/list.md"
  [ "$status" -eq 1 ]
  [[ "$output" == *"create the implementation issue"* ]]
}

@test "GitHub writes check: a prohibition is not flagged, and a gated write passes" {
  printf '%s\n' "Never post automatically." > "$WORK/doc.md"
  run ungated_writes "$WORK/doc.md"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  printf '%s\n' "Post the comment once the maintainer approves it." > "$WORK/gated.md"
  run ungated_writes "$WORK/gated.md"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
}

@test "GitHub writes check: a negated approval does not gate a write" {
  printf '%s\n' "Open a PR without approval." > "$WORK/doc.md"
  run ungated_writes "$WORK/doc.md"
  [ "$status" -eq 1 ]
  [[ "$output" == *"Open a PR without approval"* ]]
}

@test "GitHub writes check: each write needs its own gate, even after a prohibition" {
  printf '%s\n' "Never open a draft PR, but post the summary." > "$WORK/doc.md"
  run ungated_writes "$WORK/doc.md"
  [ "$status" -eq 1 ]
  [[ "$output" == *"post the summary"* ]]
}

@test "no paragraph in the skill tells an agent to post, file, open or create on GitHub without approval" {
  local files=("$SCRIPT_DIR/SKILL.md" "$PLUGIN_ROOT/README.md")
  files+=("$REFS"/*.md "$SCRIPT_DIR"/docs/*.md)
  while IFS= read -r f; do files+=("$f"); done < <(find "$SCRIPT_DIR/templates" -name '*.tmpl' | sort)
  while IFS= read -r f; do files+=("$f"); done < <(find "$PLUGIN_ROOT/agents" "$PLUGIN_ROOT/commands" -name '*.md' | sort)
  run ungated_writes "${files[@]}"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  # Board writes follow the board mapping's own blanket rule.
  grep -q "Every board write needs the maintainer's approval" "$REFS/board-mapping.md"
}

# --- Generated templates follow the approval rule and the handoff gate ---

@test "the generated AGENTS.md opens the promotion PR only with the maintainer's approval" {
  local tmpl="$SCRIPT_DIR/templates/AGENTS.md.tmpl" step
  step=$(grep -E '^[0-9]+\. .*promotion PR' "$tmpl")
  [ -n "$step" ]
  grep -q "With the maintainer's approval, open the promotion PR" <<< "$step"
  grep -q "Every write to GitHub waits for the maintainer's approval" "$tmpl"
}

@test "the generated AGENTS.md sends the handoff before step definitions are written" {
  local tmpl="$SCRIPT_DIR/templates/AGENTS.md.tmpl" promotion handoff steps
  promotion=$(grep -nE '^[0-9]+\. .*open the promotion PR' "$tmpl" | cut -d: -f1)
  handoff=$(grep -nE '^[0-9]+\. .*draft the handoff' "$tmpl" | cut -d: -f1)
  steps=$(grep -nE '^[0-9]+\. Step definitions' "$tmpl" | cut -d: -f1)
  [ -n "$promotion" ]
  [ -n "$handoff" ]
  [ -n "$steps" ]
  [ "$promotion" -lt "$handoff" ]
  [ "$handoff" -lt "$steps" ]
  grep -q "implementation-level open-questions check" <<< "$(sed -n "${handoff}p" "$tmpl")"
}

@test "the generated README's artifact flow passes through the handoff before step definitions" {
  local tmpl="$SCRIPT_DIR/templates/README.md.tmpl" promotion handoff steps
  promotion=$(grep -n "^Promotion PR" "$tmpl" | cut -d: -f1)
  handoff=$(grep -n "^Handoff " "$tmpl" | cut -d: -f1)
  steps=$(grep -n "^Step Definitions" "$tmpl" | cut -d: -f1)
  [ -n "$promotion" ]
  [ -n "$handoff" ]
  [ -n "$steps" ]
  [ "$handoff" -eq $((promotion + 2)) ]
  [ "$steps" -eq $((handoff + 2)) ]
  grep -qF 'the implementation-level open-questions check exits 0' <<< "$(sed -n "${handoff}p" "$tmpl")"
  grep -q "maintainer's approval" <<< "$(sed -n "${promotion}p" "$tmpl")"
}

@test "the generated README states the send condition as the implementation-level check exiting 0" {
  local tmpl="$SCRIPT_DIR/templates/README.md.tmpl"
  refute_grep -q "no implementation-level" "$tmpl"
  [ "$(grep -cF 'the implementation-level open-questions check exits 0' "$tmpl")" -eq 2 ]
}

# --- Findings from review: pinning, delta targets, cleanup, gates ---

@test "the handoff keeps ratified documents pinned and links later answers and release questions separately" {
  local text template example answers ship
  text=$(joined "$REFS/implementation-handoff.md")
  grep -q "The ratified documents stay pinned to the promotion PR's merge commit" <<< "$text"
  grep -q "An answer approved after the merge is linked separately, with the question it answers" <<< "$text"
  grep -q "listed and linked as of the commit the handoff is sent from" <<< "$text"
  grep -q "A change of meaning is a revision of the ratified change" <<< "$text"
  template=$(section "$REFS/implementation-handoff.md" "Template")
  grep -q "^## Answers since ratification$" <<< "$template"
  example=$(section "$REFS/implementation-handoff.md" "Example: a feature's first change")
  refute_grep -q "Read every document below at that commit" <<< "$example"
  answers=$(sed -n '/^## Answers since ratification$/,/^## Foundation/p' <<< "$example")
  grep -qF "TRD.md#oq-1" <<< "$answers"
  grep -qF '`9b1e07d`' <<< "$answers"
  # The question is cited at the merge commit; its answer is not.
  refute_grep -qF '`4f2a9c1`' <<< "$(grep -F "answered in" <<< "$answers" | sed 's/.*answered in//')"
  ship=$(sed -n '/^## Ship signal$/,$p' <<< "$example")
  grep -qF 'as of `9b1e07d`' <<< "$ship"
}

@test "the handoff links each later question where its row exists and each answer at its home" {
  local text template
  text=$(joined "$REFS/implementation-handoff.md")
  grep -q "Link the question at a commit where its row exists" <<< "$text"
  grep -q "otherwise the commit that added it" <<< "$text"
  grep -q "Link the answer at the commit that recorded it" <<< "$text"
  grep -qF "the register's home rule ([open-questions.md](open-questions.md#homes))" <<< "$text"
  refute_grep -q "so its answer goes into the change's TRD" <<< "$text"
  refute_grep -q "together with the question it answers at the merge commit" <<< "$text"
  grep -q "listed and linked as of the commit the handoff is sent from" <<< "$text"
  template=$(section "$REFS/implementation-handoff.md" "Template")
  grep -qF "<question link at a commit where its row exists>" <<< "$template"
  grep -qF "answered in <its home and anchor>" <<< "$template"
}

@test "the handoff tells a rewritten document from an unwritten one and locates removed files at the feature root" {
  local text template
  text=$(joined "$REFS/implementation-handoff.md")
  refute_grep -qF 'A document that a delta writes with a `DOCUMENT` entry does not exist yet' <<< "$text"
  grep -qF 'A `DOCUMENT` entry that rewrites an existing document, such as the feature overview' <<< "$text"
  grep -q "A file the change removes has no payload in the change" <<< "$text"
  grep -qF 'git cat-file -e <merge-sha>:<path>' <<< "$text"
  template=$(section "$REFS/implementation-handoff.md" "Template")
  grep -qF -- '- Removed: `docs/product/features/{feature}/' <<< "$template"
  grep -qF '`docs/product/features/{target-feature}/' <<< "$(grep -F -- '- Removed:' <<< "$template")"
  grep -qF 'rewritten by `<delta path>`' <<< "$template"
}

@test "the handoff template enumerates artifacts and specs from every delta target" {
  local template contents
  template=$(section "$REFS/implementation-handoff.md" "Template")
  grep -qF 'deltas/{target-feature}/<facet>.delta.md' <<< "$template"
  grep -qF 'changes/{change}/{target-feature}/stories/' <<< "$template"
  grep -qF 'changes/{change}/{target-feature}/scenarios/' <<< "$template"
  grep -qF 'docs/product/features/{target-feature}/<facet>.md' <<< "$template"
  grep -qF 'docs/product/features/{target-feature}/{target-feature}-spec.md' <<< "$template"
  contents=$(section "$REFS/implementation-handoff.md" "Contents" | tr -s '\n ' '  ')
  grep -q "every document a delta targets" <<< "$contents"
}

@test "triage's answered branch follows the register's full cleanup rule" {
  local answered
  answered=$(grep -F -- "- **Answered:**" "$REFS/open-question-triage.md")
  grep -q "An ADR or a Decision entry in the feature log is the home only when no change record holds it" <<< "$answered"
  grep -q "every row deferred to it, directly or through other rows" <<< "$answered"
  grep -q "change archive" <<< "$answered"
  grep -qF "**Deferred to**" <<< "$answered"
  grep -qF "](open-questions.md#homes)" <<< "$answered"
}

@test "downstream comments never go in a Deferred to cell" {
  local text
  text=$(joined "$REFS/downstream-comments.md")
  refute_grep -qF "**Approval** or **Deferred to** cell" <<< "$text"
  refute_grep -qF "**Deferred to** always links" <<< "$text"
  grep -qF "An active deferral's **Deferred to** links the target's row in the bundle" <<< "$text"
  grep -q "keeps the original destination as plain text and links the answer's home" <<< "$text"
  # The validator refuses a comment URL as a deferral target.
  local prd="$B/$CHANGE_DIR/PRD.md"
  sed -i.bak 's#| this change | maintainer decision | — | — |#| this change | maintainer decision | [comment](https://github.com/example/calendar-sync/issues/4\#issuecomment-1) | 2026-08-20, \#87 |#' "$prd"
  rm "$prd.bak"
  grep -qF "issuecomment-1" "$prd"
  run python3 "$OQ" blocking "$B" "$CHANGE" --level release
  [ "$status" -eq 1 ]
  [[ "$output" == *"OQ-1 Deferred to must be a link to the target question's row"* ]]
}

@test "the promotion-review checklist allows a new section heading and new app-local files without base text" {
  local text
  text=$(joined "$REFS/promotion-review.md")
  refute_grep -qF 'Each `Section:` names exactly one heading.' <<< "$text"
  grep -q "A plain title that matches no heading starts a new section" <<< "$text"
  grep -qF 'A heading path, such as `Guests > Requirements`, must match exactly one heading' <<< "$text"
  grep -q "Only a plain heading title may match none" <<< "$text"
  refute_grep -q "every app-local scenario file the change adds or changes is listed with its base text" <<< "$text"
  grep -q "an app-local scenario file the change adds has no base text" <<< "$text"
}

@test "the final ratification checks update from the PR's base branch and run on the resulting head" {
  local check
  check=$(section "$REFS/ratification.md" "2. Check again before the merge" | tr -s '\n ' '  ')
  refute_grep -q "default branch" <<< "$check"
  grep -q "Update the PR branch from the PR's base branch" <<< "$check"
  grep -q "run both checks on the resulting final head" <<< "$check"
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
  grep -qF "$CHANGE_DIR/PRD.md#oq-1" "$REFS/implementation-handoff.md"
  grep -qF "open-questions.md#oq-1" "$REFS/implementation-handoff.md"
}

@test "fixture: the first change has a metadata-only overview, so its deltas describe the spec to be" {
  local overview="$B/features/shared-calendars/shared-calendars-spec.md"
  refute_grep -q "^## Facets" "$overview"
  [ ! -e "$B/features/shared-calendars/invitations.md" ]
  grep -q "^## DOCUMENT" "$B/$CHANGE_DIR/deltas/invitations.delta.md"
  grep -q "^## DOCUMENT" "$B/$CHANGE_DIR/deltas/shared-calendars-spec.delta.md"
}

@test "fixture: every product document the example handoff links exists in the fixture" {
  local example count=0 path
  example=$(section "$REFS/implementation-handoff.md" "Example: a feature's first change")
  while IFS= read -r path; do
    [ -e "$B/$path" ] || { echo "example links missing $path" >&2; return 1; }
    count=$((count + 1))
  done < <(grep -oE 'docs/product/[A-Za-z0-9_./-]+' <<< "$example" | sed -E 's#^docs/product/##; s#[.]$##; s#/$##' | sort -u)
  [ "$count" -ge 8 ]
}

@test "docs/development.md lists this suite" {
  grep -qF "nix develop -c bats plugins/product-development/skills/product-development/tests/lifecycle-review-handoff.bats" "$REPO_ROOT/docs/development.md"
}

@test "the handoff lists open release questions from hand-reviewed 0.1.0 tables" {
  local ref="$SCRIPT_DIR/references/implementation-handoff.md"
  grep -qF 'before sending, to list any open release question that applies below, and again before firing' "$ref"
  grep -qF 'and from the 0.1.0 question tables the maintainer reviewed by hand in the folders still awaiting modernization' "$ref"
}

# --- SKILL.md is a router ---

@test "SKILL.md stays a router: at most 20,000 characters and 120 lines" {
  local skill="$SCRIPT_DIR/SKILL.md" chars lines
  chars=$(python3 -c 'import sys; print(len(open(sys.argv[1], encoding="utf-8").read()))' "$skill")
  lines=$(wc -l < "$skill")
  [ "$chars" -le 20000 ] || { echo "SKILL.md has $chars characters" >&2; return 1; }
  [ "$lines" -le 120 ] || { echo "SKILL.md has $lines lines" >&2; return 1; }
}

@test "every route row names one workflow, fills every cell and links its own procedure" {
  local skill="$SCRIPT_DIR/SKILL.md" route row name cell procedure link count=0
  route=$(sed -n '/^## Route$/,/^## Implementation Boundary$/p' "$skill" | grep '^|' | grep -vE '^\|[[:space:]]*(Workflow|-)')
  [ -n "$route" ]
  # Each workflow's own row must link the reference that holds its procedure.
  local -A expected=(
    ["Project Setup"]="initialization.md"
    ["Foundation workflow"]="product-constitution.md product-vision.md"
    ["Ideas"]="idea-discovery-and-spikes.md"
    ["Discovery and Design"]="idea-discovery-and-spikes.md#idea-discovery changes-and-deltas.md#classifying-the-work"
    ["Requirements"]="requirements.md"
    ["User Stories"]="user-stories.md"
    ["BDD Scenarios"]="bdd-scenarios.md"
    ["Promotion"]="ratification.md promotion-review.md"
    ["Handoff"]="implementation-handoff.md"
    ["Implementation"]="implementation-handoff.md idea-discovery-and-spikes.md#idea-discovery"
    ["Release Check"]="open-questions.md"
    ["Ship Signal and Canonization"]="canonization.md"
    ["Modernization"]="modernization.md"
    ["Retrofit"]="retrofit.md"
    ["Spikes"]="idea-discovery-and-spikes.md#spikes"
    ["Open-question triage"]="open-question-triage.md"
    ["Tech decisions"]="tech-decisions.md"
    ["Compliance research"]="compliance-research.md"
    ["Downstream comments"]="downstream-comments.md"
    ["Feature tags"]="feature-tags.md"
  )
  # Trims leading and trailing whitespace, tabs included.
  trim() { local v="$1"; v="${v#"${v%%[![:space:]]*}"}"; v="${v%"${v##*[![:space:]]}"}"; printf '%s' "$v"; }
  # A procedure cell holds only complete Markdown links into references/, comma-separated.
  local one='\[[^][]+\]\(references/[a-z-]+\.md(#[a-z0-9-]+)?\)'
  local -A seen=()
  while IFS= read -r row; do
    count=$((count + 1))
    # Four cells: workflow, entry condition, gate with its evidence, procedure.
    [ "$(tr -cd '|' <<< "$row" | wc -c)" -eq 5 ] || { echo "not four cells: $row" >&2; return 1; }
    for i in 2 3 4 5; do
      cell=$(trim "$(cut -d'|' -f"$i" <<< "$row")")
      [ -n "$cell" ] || { echo "empty cell $i: ${row:0:60}" >&2; return 1; }
    done
    # Workflow names are unique once trimmed.
    name=$(trim "$(cut -d'|' -f2 <<< "$row")")
    [ -z "${seen[$name]:-}" ] || { echo "duplicate workflow row: $name" >&2; return 1; }
    seen[$name]=1
    [ -n "${expected[$name]:-}" ] || { echo "unexpected workflow row: $name" >&2; return 1; }
    procedure=$(trim "$(cut -d'|' -f5 <<< "$row")")
    grep -qE "^$one(, $one)*\$" <<< "$procedure" || { echo "$name: procedure cell is not a list of complete links: $procedure" >&2; return 1; }
    for link in ${expected[$name]}; do
      grep -qF "](references/$link)" <<< "$procedure" || { echo "$name does not link $link in its procedure cell" >&2; return 1; }
    done
    for link in $(grep -oE '\(references/[a-z-]+\.md' <<< "$row" | tr -d '('); do
      [ -f "$SCRIPT_DIR/$link" ] || { echo "missing $link" >&2; return 1; }
    done
  done <<< "$route"
  [ "$count" -eq "${#expected[@]}" ]
  [ "${#seen[@]}" -eq "${#expected[@]}" ]
  # The catalogs are gone; the route reaches every reference.
  refute_grep -q '^## Reference Files' "$skill"
  refute_grep -q '^## Templates' "$skill"
  local ref
  for ref in "$REFS"/*.md; do
    grep -qF "](references/$(basename "$ref"))" "$skill" || grep -qF "](references/$(basename "$ref")#" "$skill" \
      || { echo "SKILL.md does not reach $(basename "$ref")" >&2; return 1; }
  done
}

@test "the handoff and release gates pass with --pending only after the maintainer reads the pending 0.1.0 tables" {
  local skill="$SCRIPT_DIR/SKILL.md" row
  for row in "$(grep '^| Handoff |' "$skill")" "$(grep '^| Release Check |' "$skill")"; do
    [ -n "$row" ]
    # The condition sits in the gate cell, not only in the linked note.
    grep -qE "With \`--pending\`, (it|each) passes only when it exits 0 and the maintainer, reading the pending folders' 0\.1\.0 question tables, finds none that holds the change" <<< "$(cut -d'|' -f4 <<< "$row")" \
      || { echo "no pending condition: ${row:0:40}" >&2; return 1; }
    grep -qF '](references/open-questions.md#while-modernization-is-in-progress)' <<< "$row"
  done
  # The release gate covers both targets: the change and the delivery-plan step.
  grep '^| Release Check |' "$skill" | grep -q 'finds none that holds the change or the step'
  grep -q "the gate passes only when the check exits 0 and that reading finds none that holds it" <<< "$(joined "$REFS/open-questions.md")"
  # The release gate keeps its owner when merging the implementation PR is the signal.
  grep '^| Release Check |' "$skill" | grep -qF 'when merging the implementation PR is the ship signal, the implementation workflow runs the Release Check before that merge'
  # The handoff guide states the same two-part pass, for sending and for the release checks.
  local handoff sent ship
  handoff="$REFS/implementation-handoff.md"
  sent=$(awk '/^## / { on = ($0 == "## When it is sent") } on' "$handoff" | tr -s '\n ' '  ')
  ship=$(awk '/^## / { on = ($0 == "## The ship signal and the release check") } on' "$handoff" | tr -s '\n ' '  ')
  [ -n "$sent" ] && [ -n "$ship" ]
  refute_grep -q "Exit 0 means it can be sent" <<< "$sent"
  grep -qF "sending also needs the maintainer to read the pending folders' 0.1.0 question tables and find none that holds the change" <<< "$sent"
  grep -qF "passes only when it exits 0 and the maintainer, reading the pending folders' 0.1.0 question tables by hand, finds none that holds the change or the step" <<< "$ship"
}

@test "requirements keeps missing or unapproved deltas, and stories need approved deltas" {
  local skill="$SCRIPT_DIR/SKILL.md"
  grep '^| Requirements |' "$skill" | grep -qF 'or a PRD, TRD or delta is drafted, not yet approved, or the deltas are missing: finish them and their approval.'
  # The prerequisite comes before both branches: new stories and finishing drafted ones.
  grep -qF '| User Stories | Needs the PRD, TRD and deltas approved. No stories yet; or stories drafted, not yet approved, or without acceptance criteria: finish them. |' "$skill"
  refute_grep -q '^| User Stories | PRD and TRD approved' "$skill"
  grep -qF "Start only once the change's PRD, TRD and deltas are approved. The same prerequisite holds for finishing stories already drafted" "$REFS/user-stories.md"
  # The approval order names the PRD and TRD, with their deltas, before stories.
  grep -qF 'Human approval order: the design; the PRD, before the TRD is written; the PRD and TRD, with their deltas, before stories; the stories; then the scenarios.' "$skill"
  grep -qF 'The TRD, and then the deltas, are approved before User Stories starts' "$REFS/requirements.md"
}

@test "the clear-requirements shortcut needs the maintainer's approval of the shaping document" {
  local skill="$SCRIPT_DIR/SKILL.md" boundary
  boundary=$(sed -n '/^## Implementation Boundary$/,/^## Stop Conditions$/p' "$skill" | tr -s '\n ' '  ')
  grep -qF "never the approved shaping document: write them as the change's shaping document, provenance record included, and get the maintainer's approval of it as the design" <<< "$boundary"
  grep '^| Discovery and Design |' "$skill" | grep -qF 'Clear requirements: the maintainer approves the shaping document as the design.'
}

@test "ideas only capture, discovery shapes, and spikes route to the spike procedure" {
  local skill="$SCRIPT_DIR/SKILL.md"
  grep -qF '| Ideas | An early idea to capture that nobody is shaping yet. | None: capture it in `docs/product/ideas/`; no discovery or design runs. |' "$skill"
  grep -q '^| Discovery and Design | Shaping starts: ' "$skill"
  refute_grep -q '^| Discovery and Design | An idea' "$skill"
  grep -qE '^\| Spikes \| A shaping question needs a prototype to answer it, or the user asks for a spike\. \| Run a spike; ' "$skill"
  # The implementation row tells the agent to run idea discovery; the route-table test checks its link.
  grep '^| Implementation |' "$skill" | grep -q 'Run idea discovery first'
}

@test "the overwrite stop condition covers promotion only, so meaning-preserving edits stay allowed" {
  local skill="$SCRIPT_DIR/SKILL.md" stop
  stop=$(sed -n '/^## Stop Conditions$/,/^## Context and Scripts$/p' "$skill")
  grep -qF 'promotion hits a collision, or the promotion move would overwrite a ratified document' <<< "$stop"
  grep -q 'never overwrite during promotion' <<< "$stop"
  refute_grep -q 'a write would overwrite a ratified document' <<< "$stop"
  grep -q "Only edits that don't change meaning (typos, links, clarifications) go directly into ratified documents" "$skill"
}
