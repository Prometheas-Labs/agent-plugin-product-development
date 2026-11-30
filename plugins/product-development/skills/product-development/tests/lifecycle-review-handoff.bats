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
    grep -qF "\`references/$ref.md\`" "$SCRIPT_DIR/SKILL.md" || { echo "SKILL.md does not link $ref" >&2; return 1; }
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
  grep -qF "scripts/open-questions.py blocking docs/product {feature}/{change} --level design" <<< "$text"
  grep -q "reports anything else that is still open" <<< "$text"
  grep -qF "scripts/open-questions.py blocking docs/product {feature}/{change} --level release" <<< "$text"
  grep -q "references/changes-and-deltas.md\|changes-and-deltas.md" <<< "$text"
  grep -q "open-questions.md" <<< "$text"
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
  promotion=$(sed -n '/^### Promotion/,/^### Handoff/p' "$SCRIPT_DIR/SKILL.md")
  grep -qF '`references/ratification.md`' <<< "$promotion"
  grep -qF '`references/promotion-review.md`' <<< "$promotion"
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
  grep -qF "scripts/open-questions.py index docs/product" <<< "$text"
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
  grep -qF "scripts/open-questions.py blocking docs/product {feature}/{change} --level implementation" <<< "$text"
}

@test "the handoff carries the release check to whoever fires the ship signal" {
  local text
  text=$(joined "$REFS/implementation-handoff.md")
  grep -q "Whoever fires the ship signal runs the release check first" <<< "$text"
  grep -q "the implementation workflow runs it before that merge" <<< "$text"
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

@test "SKILL.md has a Handoff workflow between Promotion and Implementation Planning" {
  local skill="$SCRIPT_DIR/SKILL.md" promotion handoff planning
  promotion=$(grep -n "^### Promotion$" "$skill" | cut -d: -f1)
  handoff=$(grep -n "^### Handoff$" "$skill" | cut -d: -f1)
  planning=$(grep -n "^### Implementation Planning$" "$skill" | cut -d: -f1)
  [ -n "$promotion" ] && [ -n "$handoff" ] && [ -n "$planning" ]
  [ "$promotion" -lt "$handoff" ] && [ "$handoff" -lt "$planning" ]
  local text
  text=$(sed -n '/^### Handoff$/,/^### Implementation Planning$/p' "$skill")
  grep -qF '`references/implementation-handoff.md`' <<< "$text"
  grep -qF -- "--level implementation" <<< "$text"
  grep -q '^\*\*Gate:\*\* Do not start implementation until the handoff has been sent' <<< "$text"
}

@test "the lifecycle map and workflow selection place the handoff before implementation" {
  local skill="$SCRIPT_DIR/SKILL.md" map
  map=$(sed -n '/^## Lifecycle Map/,/^## Stages/p' "$skill")
  local promotion handoff planning
  promotion=$(grep -n "^Promotion " <<< "$map" | cut -d: -f1)
  handoff=$(grep -n "^Handoff " <<< "$map" | cut -d: -f1)
  planning=$(grep -n "^Implementation Planning " <<< "$map" | cut -d: -f1)
  [ -n "$promotion" ] && [ -n "$handoff" ] && [ -n "$planning" ]
  [ "$promotion" -lt "$handoff" ] && [ "$handoff" -lt "$planning" ]
  grep -qE '^\| Ratified change in `features/\{feature\}/changes/`, handoff not sent \| Handoff \|$' "$skill"
  grep -q "^\*\*Trigger:\*\* The handoff has been sent" <<< "$(sed -n '/^### Implementation Planning$/,/^### Release Check$/p' "$skill")"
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

@test "no paragraph in the skill tells an agent to post, file or open on GitHub without approval" {
  run python3 - "$SCRIPT_DIR" "$PLUGIN_ROOT" <<'PY'
import re, sys
from pathlib import Path
skill, plugin = Path(sys.argv[1]), Path(sys.argv[2])
files = [skill / "SKILL.md", plugin / "README.md"]
files += sorted((skill / "references").glob("*.md"))
files += sorted((skill / "templates").rglob("*.tmpl"))
files += sorted((skill / "docs").glob("*.md"))
files += sorted((plugin / "agents").rglob("*.md")) + sorted((plugin / "commands").rglob("*.md"))
verb = re.compile(
    r"\b(?:posts?|posted|posting)\b(?![-\w])"
    r"|\bfil(?:e|es|ed|ing)\b (?:an|the|its) (?:implementation )?issue"
    r"|\bopens? (?:a|the) (?:promotion |canonization )?PR\b",
    re.I)
bad = []
for f in files:
    for para in re.split(r"\n\s*\n", f.read_text()):
        if verb.search(para) and not re.search(r"approv", para, re.I):
            bad.append(f"{f.relative_to(plugin)}: {para.strip()[:120]}")
print("\n".join(bad))
sys.exit(1 if bad else 0)
PY
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  # Board writes follow the board mapping's own blanket rule.
  grep -q "Every board write needs the maintainer's approval" "$REFS/board-mapping.md"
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
