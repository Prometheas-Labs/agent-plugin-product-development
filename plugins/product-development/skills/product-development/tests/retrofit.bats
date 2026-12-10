#!/usr/bin/env bats

# Tests for the retrofit guide: the reference that takes a codebase with no
# specs, or specs only in other formats, to a set of features in the right
# stages. The retrofit is the maintainer's and the agent's work, so these
# tests check what can be checked mechanically: the reference's sections and
# statements, the lens prompt templates, the example inventory, the links to
# it, and the synthetic fixture of what the example seeds.

export PYTHONDONTWRITEBYTECODE=1

SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../../.." && pwd)"
REF="$SCRIPT_DIR/references/retrofit.md"
SKILL="$SCRIPT_DIR/SKILL.md"
PROFILE="$SCRIPT_DIR/scripts/okf-profile.py"
VALIDATOR="$SCRIPT_DIR/tests/vendor/okf/validate.py"
FIXTURE="$SCRIPT_DIR/tests/fixtures/retrofit"
WAYFINDER_URL="https://github.com/mattpocock/skills/tree/main/skills/engineering/wayfinder"

LENSES=(
  "Domain model"
  "Screens and flows"
  "API and CLI surface"
  "Jobs and integrations"
  "Roles and feature flags"
  "Tests"
  "Prior specs"
  "History"
)

setup() {
  WORK="$(mktemp -d)"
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

# The text of the reference section whose heading matches the given ERE,
# up to the next heading of the same or a higher level, wrapped lines
# joined. A heading inside a code fence doesn't end the section.
section() {
  awk -v pat="$1" '
    /^(```|~~~)/ { fence = !fence }
    !fence && /^#+ / {
      level = length($0) - length(substr($0, index($0, " ")))
      if (on && level <= depth) on = 0
      if (!on && $0 ~ pat) { on = 1; depth = level }
    }
    on' "$REF" | tr -s '\n ' '  '
}

# The body of the first fenced block under the lens template heading for
# the given lens.
lens_template() {
  awk -v name="$1" '
    !fence && /^#+ / { on = ($0 == "### " name) }
    on && /^```/ { if (fence) exit; fence = 1; next }
    on && fence' "$REF"
}

# The example inventory: the fenced block under the worked example's
# inventory heading.
example_inventory() {
  awk '
    !fence && /^#+ / { on = ($0 ~ /^### The inventory/) }
    on && /^```/ { if (fence) exit; fence = 1; next }
    on && fence' "$REF"
}

# --- The reference ---

@test "retrofit reference documents the four steps in order" {
  [ -f "$REF" ]
  local steps
  steps=$(grep '^### [1-9]\. ' "$REF")
  [ "$steps" = "$(printf '%s\n' \
    '### 1. Maintainer braindump' \
    '### 2. Feature lenses' \
    '### 3. Feature inventory' \
    '### 4. Routing')" ]
}

@test "step 1 interviews the maintainer the way the Vision Grill does" {
  local text
  text=$(section '^### 1\. ')
  grep -q "Vision Grill" <<< "$text"
  grep -q "one question at a time" <<< "$text"
  grep -qi "what the product does" <<< "$text"
  grep -qi "for whom" <<< "$text"
  grep -qi "which parts matter and which are dead" <<< "$text"
}

@test "step 2 names the eight lenses, each run by its own subagent" {
  local text lens
  text=$(section '^### 2\. ')
  grep -q "its own subagent" <<< "$text"
  grep -q "candidate features with evidence" <<< "$text"
  for lens in "${LENSES[@]}"; do
    grep -qi "\*\*$lens\*\*" <<< "$text" || { echo "step 2 lacks lens: $lens" >&2; return 1; }
  done
  # @feature tags are optional evidence, per the feature-tags reference.
  grep -q "feature-tags.md" <<< "$text"
}

@test "each lens has a short prompt template that returns candidate features with evidence" {
  local lens template lines
  for lens in "${LENSES[@]}"; do
    template=$(lens_template "$lens")
    [ -n "$template" ] || { echo "no template for lens: $lens" >&2; return 1; }
    grep -qi "candidate features" <<< "$template" || { echo "$lens: no candidate features" >&2; return 1; }
    grep -qi "evidence" <<< "$template" || { echo "$lens: no evidence" >&2; return 1; }
    lines=$(wc -l <<< "$template")
    [ "$lines" -le 15 ] || { echo "$lens: template has $lines lines" >&2; return 1; }
  done
  # Exactly eight lens templates.
  [ "$(awk '/^## Lens prompt templates/{on=1; next} on && /^## /{on=0} on && /^### /' "$REF" | wc -l | tr -d ' ')" -eq 8 ]
}

@test "the lens report format has evidence and the code each candidate spans" {
  local text
  text=$(section '^## Lens prompt templates')
  grep -qE '\| Candidate feature \|.*\| Evidence \| Code it spans \|' <<< "$text"
  grep -qi "read-only" <<< "$text"
}

@test "step 3 reconciles one inventory the maintainer approves, which ratifies nothing" {
  local text
  text=$(section '^### 3\. ')
  grep -q "maintainer approves" <<< "$text"
  grep -q "scope for the retrofit only" <<< "$text"
  grep -q "ratifies nothing" <<< "$text"
  grep -q "no feature reaches \`features/\` without a promotion PR" <<< "$text"
  grep -q "the code they span" <<< "$text"
}

@test "the inventory is working material, kept out of docs/product/, deleted once the features are seeded" {
  local text
  text=$(section '^### 3\. ')
  grep -q "working material" <<< "$text"
  grep -q "deleted once its features are seeded" <<< "$text"
  grep -q "outside \`docs/product/\`" <<< "$text"
}

@test "step 4 routes each approved feature to modernization, shaping/ or ideas/" {
  local text
  text=$(section '^### 4\. ')
  grep -q "\[modernization.md\](modernization.md)" <<< "$text"
  grep -q "0\.1\.0 specs" <<< "$text"
  grep -q '`shaping/`' <<< "$text"
  grep -q '`ideas/`' <<< "$text"
  grep -q "only a direction" <<< "$text"
}

@test "specs in other formats are evidence for shaping, and code alone never admits a spec" {
  local text
  text=$(joined "$REF")
  grep -q "Specs in other formats count as evidence for shaping" <<< "$text"
  grep -q "Code alone never admits a spec to \`features/\`" <<< "$text"
  grep -q "Spec Kit" <<< "$text"
  grep -q "OpenSpec" <<< "$text"
}

@test "market and positioning details go to research notes" {
  local text
  text=$(joined "$REF")
  grep -q "Market and positioning details" <<< "$text"
  grep -q "product-vision.md#market-context-research-note" <<< "$text"
}

@test "retiring a document needs the maintainer's approval under the modernization guide's rules" {
  local text
  text=$(joined "$REF")
  grep -q "modernization.md#7-retire-artifacts-with-approval" <<< "$text"
  grep -q "maintainer's approval" <<< "$text"
}

@test "the wayfinder rule: five thresholds, two of them, and the user invokes it" {
  local text
  text=$(section '^## Large codebases')
  [ -n "$text" ]
  grep -q "at least two" <<< "$text"
  grep -q "more than 5 apps or packages" <<< "$text"
  grep -q "more than about 1,000 source files" <<< "$text"
  grep -q "more than one surface" <<< "$text"
  grep -q "two or more sources of prior specs" <<< "$text"
  grep -q "more than about 10 candidate features" <<< "$text"
  grep -q "disable-model-invocation" <<< "$text"
  grep -q "the user invokes it" <<< "$text"
  grep -q "explains why" <<< "$text"
  grep -q "doesn't ship it" <<< "$text"
}

@test "the wayfinder rule links its public source, and the four steps work without it" {
  local text
  text=$(section '^## Large codebases')
  grep -qF "]($WAYFINDER_URL)" <<< "$text"
  grep -q "The four steps work without it" <<< "$text"
  grep -q "not installed" <<< "$text"
}

@test "wayfinder's issues on a GitHub tracker are GitHub writes the maintainer approves" {
  local text
  text=$(section '^## Large codebases')
  grep -q "GitHub Writes" <<< "$text"
  grep -q "map and child issues" <<< "$text"
  grep -q "invoking it starts it" <<< "$text"
  grep -q "approve each GitHub write" <<< "$text"
  grep -q "helper workflow" <<< "$text"
  grep -qi "local Markdown tracker" <<< "$text"
}

@test "one subagent per lens, which covers each package, the shared root files and the whole history" {
  local step2 large preamble
  step2=$(section '^### 2\. ')
  large=$(section '^## Large codebases')
  grep -q "one subagent per lens" <<< "$step2"
  grep -q "one subagent per lens" <<< "$large"
  grep -q "package by package" <<< "$large"
  grep -q "shared root files" <<< "$large"
  grep -q "whole repository's history" <<< "$large"
  # No per-package split that would multiply subagents or miss the root.
  refute_grep -qiE "one subagent per (part|app|package)|split each lens" <<< "$large"
  preamble=$(awk '/^Every lens subagent gets this preamble/{on=1} on && /^```/{n++; if (n==2) exit; next} on && n==1' "$REF")
  grep -q "shared root files" <<< "$preamble"
  grep -q "whole repository's history" <<< "$preamble"
  # The worked example runs eight subagents and reads the root-level openspec/.
  grep -q "Eight subagents" <<< "$(section '^## Worked example')"
  grep -q "root-level \`openspec/\`" <<< "$(section '^## Worked example')"
}

@test "a project with 0.1.0 scaffolding reconciles it before seeding, as modernization does" {
  local text
  text=$(section '^## How it runs')
  grep -qF "(modernization.md#how-it-runs)" <<< "$text"
  grep -q "docs/product/AGENTS.md" <<< "$text"
  grep -q "before seeding" <<< "$text"
  # The worked example has 0.1.0 scaffolding and reconciles it.
  grep -q "reconcile" <<< "$(section '^## Worked example')"
}

@test "a mixed retrofit prepares a 0.1.0 constitution and vision before its profile check" {
  local text finish
  text=$(section '^## How it runs')
  grep -q "A 0.1.0 constitution and vision have no front matter until the modernization guide's setup adds it" <<< "$text"
  grep -qF '](okf-profile.md#front-matter)' <<< "$text"
  grep -qF '](product-vision.md#splitting-an-existing-vision)' <<< "$text"
  grep -q "before the retrofit PR's profile check" <<< "$text"
  # The same wording as Setup's note on a 0.1.0 upgrade.
  grep -q "constitution and vision have no front matter until the modernization guide's setup adds it" \
    <<< "$(joined "$SCRIPT_DIR/references/initialization.md")"
  finish=$(section '^## Finishing the retrofit PR')
  grep -qF 'a 0.1.0 constitution and vision are prepared first ([How it runs](#how-it-runs))' <<< "$finish"
}

@test "an already-live change stops at its promotion PR and gets no invented ship signal" {
  local text
  text=$(section '^### 4\. ')
  grep -q "stops at the promotion PR" <<< "$text"
  grep -q "no Shipped entry" <<< "$text"
  grep -q "stays Ratified" <<< "$text"
  # The handoff still applies; only recording Shipped pauses.
  grep -q "The handoff still applies" <<< "$text"
  grep -qF "](implementation-handoff.md)" <<< "$text"
  grep -q "The pause is at recording Shipped" <<< "$text"
}

@test "the finish commands regenerate both indexes before their checks" {
  local block
  block=$(awk '
    !fence && /^## / { on = ($0 == "## Finishing the retrofit PR") }
    on && /^```/ { if (fence) exit; fence = 1; next }
    on && fence' "$REF")
  [ -n "$block" ]
  local oq_index oq_check
  oq_index=$(grep -n 'open-questions.py" index --pending {unconverted} docs/product$' <<< "$block" | cut -d: -f1)
  oq_check=$(grep -n 'open-questions.py" check --pending {unconverted} docs/product$' <<< "$block" | cut -d: -f1)
  [ -n "$oq_index" ] && [ -n "$oq_check" ] && [ "$oq_index" -lt "$oq_check" ]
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
  block=$(awk '
    !fence && /^## / { on = ($0 == "## Finishing the retrofit PR") }
    on && /^```/ { if (fence) exit; fence = 1; next }
    on && fence' "$REF")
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

@test "the reference uses the glossary's terms and names no real project" {
  local text named
  text=$(joined "$REF")
  grep -q "CONTEXT.md" <<< "$text"
  # Words the glossary avoids for retrofit, feature inventory, feature lens
  # and modernization.
  refute_grep -qiE "\bonboard|\bbackfill|feature map|survey angle|\bmigrat|\bupgrad|\bphase\b" "$REF"
  # Every feature it names is a placeholder or one of the example's.
  named=$(grep -oE '(features|shaping|ideas)/[A-Za-z0-9{}<>_-]+' "$REF" | sort -u |
    grep -vxE '(features|shaping|ideas)/(\{feature\}(--\{change\})?|\{idea\}|<feature-id>|due-date-reminders|recurring-tasks--repeat-schedules|time-tracking)' || true)
  [ -z "$named" ] || { echo "unexpected names: $named" >&2; return 1; }
  # Its only links outside the skill are the wayfinder source.
  refute_grep -qE 'https?://' <<< "$(grep -oE 'https?://[^ )>]+' "$REF" | grep -vxF "$WAYFINDER_URL" || true)"
  grep -qF "tests/fixtures/retrofit/" <<< "$text"
}

@test "every relative link in the reference resolves, anchors included" {
  run python3 -I - "$REF" <<'EOF'
import re, sys
from pathlib import Path

ref = Path(sys.argv[1])

def slugs(path):
    out, fence = set(), False
    for line in path.read_text().splitlines():
        if line.startswith(("```", "~~~")):
            fence = not fence
        if fence or not line.startswith("#"):
            continue
        title = line.lstrip("#").strip().lower()
        title = re.sub(r"[^\w\- ]", "", title)
        out.add(title.replace(" ", "-"))
    return out

bad = []
text = re.sub(r"```.*?```", "", ref.read_text(), flags=re.S)
for target in re.findall(r"\]\(([^)]+)\)", text):
    if re.match(r"[a-z]+://", target):
        continue
    path, _, anchor = target.partition("#")
    dest = (ref.parent / path).resolve() if path else ref
    if not dest.exists():
        bad.append(target)
    elif anchor and dest.is_file() and anchor not in slugs(dest):
        bad.append(target)
print("\n".join(bad))
sys.exit(1 if bad else 0)
EOF
  [ "$status" -eq 0 ] || { echo "broken links: $output" >&2; return 1; }
}

# --- The worked example ---

@test "the example inventory routes one feature to each destination" {
  local inventory destinations
  inventory=$(example_inventory)
  [ -n "$inventory" ]
  grep -q "ratifies nothing" <<< "$inventory"
  # The Destination column of each data row.
  destinations=$(grep -E '^\| `' <<< "$inventory" | awk -F'|' '{ gsub(/^ +| +$/, "", $(NF-1)); print $(NF-1) }' | sort)
  [ "$destinations" = "$(printf '%s\n' '`ideas/`' '`shaping/`' 'modernization' | sort)" ] ||
    { echo "destinations: $destinations" >&2; return 1; }
}

@test "the example uses a synthetic task-tracker product and runs without wayfinder" {
  local text
  text=$(section '^## Worked example')
  grep -q "task tracker" <<< "$text"
  grep -q "wayfinder" <<< "$text"
  grep -qi "declines" <<< "$text"
}

# --- The fixture: what the example seeds ---

@test "fixture: the seeded documents sit in their stages" {
  [ -f "$FIXTURE/ideas/time-tracking.md" ]
  [ -f "$FIXTURE/shaping/recurring-tasks--repeat-schedules/repeat-schedules.md" ]
  [ -f "$FIXTURE/features/due-date-reminders/PRD.md" ]
  [ -f "$FIXTURE/features/due-date-reminders/TRD.md" ]
  ls "$FIXTURE"/research/*.md | grep -vq '/index\.md$'
  # Code alone admits nothing: features/ holds only the 0.1.0 folder
  # routed to modernization, and the generated index.
  local features
  features=$(cd "$FIXTURE/features" && find . -type f | sort)
  [ "$features" = "$(printf '%s\n' ./due-date-reminders/PRD.md ./due-date-reminders/TRD.md ./index.md)" ] ||
    { echo "features/: $features" >&2; return 1; }
  # The feature routed to modernization keeps its 0.1.0 documents untouched.
  refute_grep -q '^---$' "$FIXTURE/features/due-date-reminders/PRD.md"
}

@test "fixture: the shaping document cites the prior spec as evidence and has no x-amends" {
  local doc="$FIXTURE/shaping/recurring-tasks--repeat-schedules/repeat-schedules.md"
  grep -q "^type: shaping$" "$doc"
  refute_grep -q "^x-amends:" "$doc"
  grep -q "OpenSpec" "$doc"
  grep -q "| Evidence |" "$doc"
}

@test "fixture: the provenance evidence links each source, with synthetic links only" {
  local doc="$FIXTURE/shaping/recurring-tasks--repeat-schedules/repeat-schedules.md" evidence urls
  evidence=$(grep '^| Evidence |' "$doc")
  grep -qE '\]\([^)]*openspec/specs/recurring-tasks/spec\.md\)' <<< "$evidence"
  grep -qE '\]\([^)]*recurrence[^)]*\.test\.ts[^)]*\)' <<< "$evidence"
  grep -qE '\]\([^)]*/pull/[0-9]+\)' <<< "$evidence"
  grep -qE '\]\([^)]*pulls\?q=[^)]*\)' <<< "$evidence"
  # Every link in the fixture is synthetic.
  urls=$(grep -rhoE 'https?://[^ )>]+' "$FIXTURE" | grep -vE '^https://(github\.com/example/|([a-z]+\.)?example\.com/)' || true)
  [ -z "$urls" ] || { echo "non-synthetic links: $urls" >&2; return 1; }
}

@test "fixture: the shaping document holds a live question that the register's index lists" {
  local doc="$FIXTURE/shaping/recurring-tasks--repeat-schedules/repeat-schedules.md"
  local register="$FIXTURE/open-questions.md" bundle="$WORK/product"
  grep -qF '| <a name="oq-1"></a>OQ-1 |' "$doc"
  grep -q "^type: open-questions$" "$register"
  # The register's index lists the shaping document's question.
  grep -qF '(shaping/recurring-tasks--repeat-schedules/repeat-schedules.md#oq-1)' "$register"
  cp -R "$FIXTURE" "$bundle"
  run python3 "$SCRIPT_DIR/scripts/open-questions.py" check --pending due-date-reminders "$bundle"
  [ "$status" -eq 0 ] || { echo "open-questions check: $output" >&2; return 1; }
}

@test "fixture: the seeded bundle holds no feature inventory, and none sits beside it" {
  refute_grep -rilq "feature inventory" "$FIXTURE"
  [ -z "$(find "$FIXTURE" -iname '*inventory*')" ]
  [ -z "$(find "$(dirname "$FIXTURE")" -maxdepth 1 -iname '*inventory*')" ]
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

# --- Links to the reference ---

@test "SKILL.md links the retrofit reference and routes codebases without specs to it" {
  grep -qF '](references/retrofit.md)' "$SKILL"
  grep -qE '^\| Retrofit \| [^|]*no product docs[^|]* \| .* \| \[retrofit\.md\]\(references/retrofit\.md\) \|$' "$SKILL"
  grep -q "retrofit" <<< "$(sed -n '3p' "$SKILL")"
  grep -q '^| Retrofit |' "$SKILL"
  # Each feature lens's sub-agent payload lives in the retrofit guide.
  grep -q "Give each the shared preamble, the braindump summary, the scope to read, its lens template and the report format" "$SCRIPT_DIR/references/retrofit.md"
}

@test "the feature-tags, modernization and vision references link the retrofit guide" {
  grep -q "\](retrofit.md)" "$SCRIPT_DIR/references/feature-tags.md"
  grep -q "\](retrofit.md)" "$SCRIPT_DIR/references/modernization.md"
  grep -q "\](retrofit.md)" "$SCRIPT_DIR/references/product-vision.md"
}

@test "docs/development.md runs this suite" {
  grep -qF 'nix develop -c bats plugins/product-development/skills/product-development/tests/retrofit.bats' "$REPO_ROOT/docs/development.md"
}
