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

# --- Feature bundles ---

@test "feature bundle reference lays out the bundle, its changes and its archive" {
  local ref="$SCRIPT_DIR/references/feature-bundles.md"
  [ -f "$ref" ]
  for entry in 'log.md' '{feature}-spec.md' '{facet}.md' 'changes/{change}/' \
      'deltas/{facet}.delta.md' 'changes/archive/YYYY-MM-DD-{change}/' 'stories/' 'scenarios/\*.feature'; do
    grep -q "^ *$entry" "$ref" || { echo "layout misses $entry" >&2; return 1; }
  done
  grep -q "The feature root holds shipped behavior only" "$ref"
  grep -q 'okf_version: "0.3"' "$ref"
}

@test "feature bundle reference maps OKF status from the path" {
  local ref="$SCRIPT_DIR/references/feature-bundles.md"
  grep -qE '^\| `ideas/`, `shaping/` \| `draft` \|$' "$ref"
  grep -qE '^\| `features/{feature}/changes/{change}/` .*\| `stable` \|$' "$ref"
  grep -qE '^\| Feature spec, .*\| `stable` \|$' "$ref"
  grep -qE '^\| `features/{feature}/changes/archive/` \| `deprecated` \|$' "$ref"
}

@test "spec units are headings that start with a stable ID, and scenario files are whole-file units" {
  local text
  text=$(joined "$SCRIPT_DIR/references/feature-bundles.md")
  grep -q "A unit is a heading whose text starts with the unit's ID" <<< "$text"
  grep -q "IDs are unique within the feature and never reused" <<< "$text"
  grep -q "A scenario file at the feature root is a spec unit as a whole file" <<< "$text"
  grep -q "A heading inside a fenced code block is text: it neither starts nor ends a unit" <<< "$text"
}

@test "feature spec is written in durable tense and changes only by canonization" {
  local text
  text=$(joined "$SCRIPT_DIR/references/feature-bundles.md")
  grep -q "### Durable tense" "$SCRIPT_DIR/references/feature-bundles.md"
  grep -q "Only canonization changes the meaning of a feature spec" <<< "$text"
  grep -q "No file lists, no dependencies to add or remove" <<< "$text"
}

@test "feature log replaces changelog tables and records ratification, ship signal and canonization" {
  local ref="$SCRIPT_DIR/references/feature-bundles.md"
  grep -q "## Feature log" "$ref"
  grep -q "It replaces the changelog tables" "$ref"
  for event in Ratified Shipped Canonized; do
    grep -qE "^\| $event \|" "$ref" || { echo "feature log misses $event" >&2; return 1; }
  done
}

@test "feature-log links outlive canonization: promotion PR, ship evidence, archive" {
  local tmpl="$SCRIPT_DIR/templates/documents/feature-log.md.tmpl" entry
  # changes/<change>/ is gone once the change is canonized, so no entry links it.
  refute_grep -qE '\]\(changes/[^/)]+/\)' "$tmpl" "$SCRIPT_DIR/references/feature-bundles.md" \
    "$FIXTURE"/*/shared-calendars/log.md
  entry=$(sed -n '/^- \*\*Ratified:\*\*/,/^##/p' "$tmpl")
  grep -q '^  - Links: Promotion PR #<n>$' <<< "$entry"
  # The promotion PR writes the Ratified entry, so it can't hold its own merge commit.
  refute_grep -q 'merge commit' "$tmpl" "$SCRIPT_DIR/docs/METHODOLOGY.md"
  refute_grep -rq 'Promotion PR.*merge commit' "$SCRIPT_DIR/tests/fixtures"
  grep -q "A Ratified entry links the promotion PR only" <<< "$(joined "$SCRIPT_DIR/references/feature-bundles.md")"
  entry=$(sed -n '/^- \*\*Shipped:\*\*/,/^##/p' "$tmpl")
  grep -q '^  - Evidence: ' <<< "$entry"
  entry=$(sed -n '/^- \*\*Canonized:\*\*/,$p' "$tmpl")
  grep -q '](changes/archive/<YYYY-MM-DD>-<change>/)' <<< "$entry"
  grep -qE '^\| Ratified \| .*a link to the promotion PR \|$' "$SCRIPT_DIR/references/feature-bundles.md"
}

@test "lineage log records splits, merges, drops, dropped changes and closed promotion PRs without stubs" {
  local ref="$SCRIPT_DIR/references/feature-bundles.md"
  grep -q '`docs/product/features/log.md` is the lineage log' "$ref"
  for event in "Feature split" "Feature merge" "Feature drop" "Dropped change" "Promotion PR closed without merging"; do
    grep -q "\*\*$event\*\*" "$ref" || { echo "lineage log misses $event" >&2; return 1; }
  done
  grep -q "### No stub bundles" "$ref"
  grep -q "Canonization that would delete a bundle is refused while that bundle holds any other change in \`changes/\`, Ratified or Shipped" <<< "$(joined "$ref")"
  grep -q "It is refused as well while an uncanonized change in any other feature has feature-qualified deltas that target the bundle" <<< "$(joined "$ref")"
  grep -q "links the last commit that had it" "$ref"
  grep -q "### Worked example: a merge" "$ref"
  grep -q "No \`calendar-links\` directory remains" "$ref"
}

@test "a Shipped change cannot be dropped; withdrawing shipped behavior is a new change" {
  local tmpl="$SCRIPT_DIR/templates/documents/lineage-log.md.tmpl" text
  grep -qx -- "  - State when dropped: <Shaping | In review | Ratified>" "$tmpl"
  grep -q "A Shipped change cannot be dropped" "$tmpl"
  text=$(joined "$SCRIPT_DIR/references/feature-bundles.md")
  grep -q "A Shipped change cannot be dropped: withdrawing shipped behavior is a new change that removes it, shaped, ratified and canonized like any other" <<< "$text"
  grep -q "A Shipped change in that bundle is canonized or moved, never dropped" <<< "$text"
  grep -q "A Shipped change cannot be dropped" <<< "$(joined "$SCRIPT_DIR/references/changes-and-deltas.md")"
  grep -q "drop it only if it has not shipped" "$SCRIPT_DIR/templates/features/AGENTS.md.tmpl"
}

# --- Changes and deltas ---

@test "every PRD and TRD describes a change, including the first version" {
  local text
  text=$(joined "$SCRIPT_DIR/references/changes-and-deltas.md")
  grep -q "including the feature's first version. Every PRD and TRD describes a change" <<< "$text"
  grep -q "Planning tense is correct in its PRD and TRD" <<< "$text"
  grep -q "delta text .* durable tense" <<< "$(tr 'A-Z' 'a-z' <<< "$text")"
}

@test "shaping and the PRD carry the change's provenance" {
  local ref="$SCRIPT_DIR/references/changes-and-deltas.md" req="$SCRIPT_DIR/references/requirements.md" table
  grep -q "^### Provenance" "$ref"
  table=$(sed -n '/^### Provenance/,/^## /p' "$ref")
  for row in "Current artifacts" "Affected consumers" "Compatibility constraints" "Decisions" "Evidence" "Rejected alternatives" "Non-goals and boundaries"; do
    grep -qE "^\| $row \|" <<< "$table" || { echo "provenance misses $row" >&2; return 1; }
  done
  grep -q "who decided what, and when" <<< "$table"
  grep -q "the claim each source supports" <<< "$table"
  grep -qE '^[0-9]+\. \*\*Provenance\*\*' "$req"
  grep -q "^- Provenance names the affected consumers" "$req"
  grep -qE '^\| Non-goals and boundaries \| .*active delivery team.*refactors' <<< "$table"
  grep -qE '^[0-9]+\. \*\*Provenance\*\* .*non-goals and boundaries' "$req"
  grep -qE '^- Provenance names .*non-goals and boundaries' "$req"
  grep -q "non-goals and boundaries" "$SCRIPT_DIR/docs/METHODOLOGY.md"
  grep -q "non-goals and boundaries" "$SCRIPT_DIR/templates/shaping/AGENTS.md.tmpl"
  grep -q "provenance: affected consumers, compatibility constraints, who decided what and when" "$SCRIPT_DIR/docs/METHODOLOGY.md"
  grep -q "provenance" "$SCRIPT_DIR/templates/shaping/AGENTS.md.tmpl"
}

@test "the four classifications each map to a path" {
  local ref="$SCRIPT_DIR/references/changes-and-deltas.md"
  for class in "Independent new feature" "Incremental amendment" "Evolution or migration" "Fundamental change"; do
    grep -qE "^\| $class \|" "$ref" || { echo "missing classification $class" >&2; return 1; }
  done
  grep -q 'x-amends: {feature}' "$ref"
}

@test "change states come from the path and two signals, with the OKF status mapping" {
  local ref="$SCRIPT_DIR/references/changes-and-deltas.md"
  grep -qE '^\| Idea \| `ideas/` \| — \| `draft` \|$' "$ref"
  grep -qE '^\| Shaping \| `shaping/{feature}--{change}/` \| — \| `draft` \|$' "$ref"
  grep -qE '^\| In review \| `shaping/{feature}--{change}/` \| Its promotion PR is open \| `draft` \|$' "$ref"
  grep -qE '^\| Ratified \| `features/{feature}/changes/{change}/` \| Its promotion PR merged \| `stable` \|$' "$ref"
  grep -qE '^\| Shipped \| `features/{feature}/changes/{change}/` \| A feature-log entry records the ship signal \| `stable` \|$' "$ref"
  grep -qE '^\| Canonized \| `features/{feature}/changes/archive/YYYY-MM-DD-{change}/` \| — \| `deprecated` \|$' "$ref"
  grep -qE '^\| Dropped \| Deleted \| A lineage-log entry records the drop and its reason \| — \|$' "$ref"
}

@test "a shaping directory holds one change and is named for its feature and change" {
  local text
  text=$(joined "$SCRIPT_DIR/references/changes-and-deltas.md")
  grep -q 'While shaped, a change lives in `shaping/{feature}--{change}/`, one directory per change' <<< "$text"
  grep -q "A change name is unique within its feature, including the change archive" <<< "$text"
}

@test "deltas list added, modified and removed units, and modified and removed units record base text" {
  local ref="$SCRIPT_DIR/references/changes-and-deltas.md"
  grep -qE '^\| `ADDED` \|' "$ref"
  grep -qE '^\| `MODIFIED` \| `Base text:` .* `New text:`' "$ref"
  grep -qE '^\| `REMOVED` \| `Base text:`' "$ref"
  grep -q "Copy base text from the current feature spec" "$ref"
  grep -q "make the outer fence longer than every fence inside it" "$ref"
  grep -q 'Section: Guests > Requirements' "$ref"
}

@test "deltas that touch another feature use feature-qualified targets, and moved units keep their IDs" {
  local ref="$SCRIPT_DIR/references/changes-and-deltas.md" text merge
  text=$(joined "$ref")
  grep -q '`deltas/{feature-id}/{facet}.delta.md` targets `features/{feature-id}/{facet}.md`' <<< "$text"
  grep -q "^### Moving a unit" "$ref"
  grep -q "the base check accepts an \`ADDED\` ID that the same change removes from the same feature" <<< "$text"
  grep -q "Compare units by feature and ID" <<< "$text"
  grep -q "Compare changes by feature and name" <<< "$text"
  grep -q 'a change is identified by its feature and name, written `{feature}/{change}`' <<< "$text"
  merge=$(sed -n '/^### Worked example: a merge/,/^### Worked example: a dropped change/p' "$SCRIPT_DIR/references/feature-bundles.md")
  grep -q 'deltas/calendar-links/sharing.delta.md' <<< "$merge"
  grep -q 'tests/fixtures/feature-merge/' <<< "$merge"
}

@test "overlap check runs at promotion and before merge, and catches two changes adding the same ID" {
  local text
  text=$(joined "$SCRIPT_DIR/references/changes-and-deltas.md")
  grep -q "## Overlap check" "$SCRIPT_DIR/references/changes-and-deltas.md"
  grep -q "\*\*When:\*\* when a change's promotion PR is prepared, and again just before it merges" <<< "$text"
  grep -q "another change adds with the same ID" <<< "$text"
  grep -q "Two changes adding the same ID always end with one of them renumbered" <<< "$text"
}

@test "base check runs at canonization and before the canonization PR merges, and rebases drift" {
  local text
  text=$(joined "$SCRIPT_DIR/references/changes-and-deltas.md")
  grep -q "## Base check" "$SCRIPT_DIR/references/changes-and-deltas.md"
  grep -q "\*\*When:\*\* at canonization, before the deltas are applied, and again just before the canonization PR merges" <<< "$text"
  grep -q "The maintainer confirms any change in meaning" <<< "$text"
  grep -q "the archive keeps the deltas as they were ratified" <<< "$text"
}

@test "worked example runs two parallel changes, including a same-ID addition and a rebase" {
  local ref="$SCRIPT_DIR/references/changes-and-deltas.md" example
  example=$(sed -n '/^## Worked example: two parallel changes/,/^## Shipping and canonization/p' "$ref")
  grep -q "invite-expiry" <<< "$example"
  grep -q "decline-with-note" <<< "$example"
  grep -q 'reports `FR-03` (both modify) and `FR-12` (both add)' <<< "$example"
  grep -q "Its base check fails on \`FR-03\`" <<< "$example"
  grep -q "tests/fixtures/two-canonizations/" <<< "$example"
}

@test "a change's stories and scenarios stay in the change until canonization, with a worked example" {
  local ref="$SCRIPT_DIR/references/changes-and-deltas.md"
  grep -q "## A change's stories and scenarios" "$ref"
  grep -q "A change carries its own stories and scenarios until it is canonized" "$ref"
  grep -q "changes/decline-with-note/" "$ref"
  grep -q "scenarios/invitation-responses.feature       the change's revised version" "$ref"
  grep -q "### Deferred stories and scenarios" "$ref"
  grep -q "Every story and scenario file the change adds or revises is a whole-file unit with its own entry" "$ref"
  refute_grep -q "An added story needs no entry" "$ref"
}

@test "canonization is summarized and its workflow reference is linked" {
  local text
  text=$(joined "$SCRIPT_DIR/references/changes-and-deltas.md")
  grep -q "## Shipping and canonization" "$SCRIPT_DIR/references/changes-and-deltas.md"
  grep -qF "[canonization.md](canonization.md)" <<< "$text"
  grep -q "The archive keeps the content of the ratified deltas as approved; canonization changes only their OKF \`status\`, from \`stable\` to \`deprecated\`" <<< "$text"
  refute_grep -q "The archive keeps the ratified deltas unchanged" <<< "$text"
}

# --- Document templates ---

@test "document templates carry the closed OKF types" {
  local dir="$SCRIPT_DIR/templates/documents"
  grep -q "^type: feature-spec-overview$" "$dir/feature-spec-overview.md.tmpl"
  grep -q "^type: feature-spec-facet$" "$dir/feature-spec-facet.md.tmpl"
  grep -q "^type: delta$" "$dir/delta.md.tmpl"
  grep -q "^status: stable$" "$dir/feature-spec-overview.md.tmpl"
  grep -q "^status: stable$" "$dir/feature-spec-facet.md.tmpl"
  grep -q "^status: draft$" "$dir/delta.md.tmpl"
  for section in ADDED MODIFIED REMOVED; do
    grep -q "^## $section$" "$dir/delta.md.tmpl"
  done
}

@test "log templates have no front matter" {
  for log in feature-log lineage-log; do
    local first
    first=$(head -1 "$SCRIPT_DIR/templates/documents/$log.md.tmpl")
    [ "$first" != "---" ]
  done
}

@test "log entries are one list item each under OKF date headings" {
  local file logs=()
  # NUL-separated, so a fixture path with spaces stays one path.
  while IFS= read -r -d '' file; do logs+=("$file"); done \
    < <(find "$SCRIPT_DIR/tests/fixtures" -name log.md -print0)
  [ "${#logs[@]}" -gt 0 ] || { echo "no fixture log.md found" >&2; return 1; }
  for file in "$SCRIPT_DIR"/templates/documents/{feature,lineage}-log.md.tmpl "${logs[@]}"; do
    # OKF v0.3 section 9: a flat list of entries grouped under date headings.
    # No entry has a heading of its own; its details nest inside the item.
    refute_grep -q '^###' "$file" || { echo "$file has an entry heading" >&2; return 1; }
    grep -qE '^- \*\*[A-Z][^*]*:\*\* ' "$file" || { echo "$file has no list entry" >&2; return 1; }
    # Below a date heading, every line is an entry, a nested detail, a comment or blank.
    refute_grep -vE '^(- \*\*[A-Z<][^*]*:\*\* .*|  - .*|    .*|(  )?<!-- .* -->|## .*)?$' \
      <<< "$(sed -n '/^## /,$p' "$file")" || { echo "$file has a line outside the entry list" >&2; return 1; }
  done
  for file in "$SCRIPT_DIR"/templates/documents/{feature,lineage}-log.md.tmpl; do
    # OKF v0.3 requires a log.md date heading to be the date alone, so
    # every level-two heading is exactly the date placeholder.
    grep -qx '## <YYYY-MM-DD>' "$file"
    refute_grep -vx '## <YYYY-MM-DD>' <<< "$(grep '^## ' "$file")"
  done
  refute_grep -q '^### \(Canonized\|Feature merge\|Dropped change\)' "$SCRIPT_DIR/references/feature-bundles.md"
  grep -q 'under date headings in the `## YYYY-MM-DD` form, which OKF v0.3 requires of every `log.md`' \
    <<< "$(joined "$SCRIPT_DIR/references/feature-bundles.md")"
  grep -q 'Each entry is one list item' <<< "$(joined "$SCRIPT_DIR/references/feature-bundles.md")"
  # Instructions that write log entries link the log format.
  sed -n '/^## Feature Log Conventions$/,/^## /p' "$SCRIPT_DIR/docs/METHODOLOGY.md" \
    | grep -q '(../references/feature-bundles.md#feature-log)'
  grep -q '^The promotion PR moves .*adds a Ratified entry to the feature log.*(feature-bundles.md#feature-log)' \
    "$SCRIPT_DIR/references/changes-and-deltas.md"
}

@test "feature spec templates contain no planning-tense prompts" {
  for tmpl in feature-spec-overview feature-spec-facet; do
    local file="$SCRIPT_DIR/templates/documents/$tmpl.md.tmpl"
    refute_grep -qiE '\bwill\b|to be (created|built|added)|\bplanned\b|\bproposed\b|add and remove|\b(Create|Modify|Remove)\b|\bDependencies\b|\bif .* is approved\b|changelog' "$file"
  done
}

# --- Fixture: two canonizations against one feature ---

FIXTURE="$SCRIPT_DIR/tests/fixtures/two-canonizations"
DELTAS="$SCRIPT_DIR/tests/helpers/deltas.py"

# Prints a checksum line per file under a directory, to prove a refused
# canonization changed nothing.
snapshot() {
  (cd "$1" && find . -type f | LC_ALL=C sort | xargs shasum)
}

# Copies the start state into a temp features/ directory.
stage_fixture() {
  WORK="$(mktemp -d)"
  cp -R "$FIXTURE/start/shared-calendars" "$WORK/shared-calendars"
  FEATURE="$WORK/shared-calendars"
}

@test "fixture: overlap check flags a same-ID addition and a shared modified unit" {
  run python3 "$DELTAS" overlap "$FIXTURE/start/shared-calendars/changes/invite-expiry" "$FIXTURE/drafts/shared-calendars--decline-with-note"
  [ "$status" -eq 1 ]
  grep -qx "FR-03: invite-expiry modifies; decline-with-note modifies" <<< "$output"
  grep -qx "FR-12: invite-expiry adds; decline-with-note adds" <<< "$output"
}

@test "fixture: after renumbering, the overlap check reports only the ordered FR-03" {
  run python3 "$DELTAS" overlap "$FIXTURE/start/shared-calendars/changes/invite-expiry" "$FIXTURE/start/shared-calendars/changes/decline-with-note"
  [ "$status" -eq 1 ]
  grep -qx "FR-03: invite-expiry modifies; decline-with-note modifies" <<< "$output"
  refute_grep -q "FR-12\|FR-13" <<< "$output"
}

@test "fixture: a change's stories and scenarios stay in the change until canonization" {
  local root="$FIXTURE/start/shared-calendars"
  [ ! -e "$root/stories/US-007-invitation-expiry.md" ]
  [ ! -e "$root/scenarios/invitation-expiry.feature" ]
  [ -f "$root/changes/invite-expiry/stories/US-007-invitation-expiry.md" ]
  [ -f "$root/changes/invite-expiry/scenarios/invitation-expiry.feature" ]
  # The revised scenario file differs from the shipped one until canonization.
  refute_grep -q "decline note" "$root/scenarios/invitation-responses.feature"
  grep -q "decline note" "$root/changes/decline-with-note/scenarios/invitation-responses.feature"
}

@test "fixture: the second canonization preserves the first one's edits" {
  stage_fixture

  run python3 "$DELTAS" canonize "$FEATURE" invite-expiry --date 2026-12-01
  [ "$status" -eq 0 ]
  grep -q "An expired invitation cannot be accepted." "$FEATURE/invitations.md"
  [ -f "$FEATURE/scenarios/invitation-expiry.feature" ]
  # Canonizing one change leaves the other change's files in the change.
  [ ! -e "$FEATURE/stories/US-008-decline-with-note.md" ]
  refute_grep -q "decline note" "$FEATURE/scenarios/invitation-responses.feature"

  # decline-with-note was written against FR-03 before invite-expiry
  # changed it. The base check catches the drift.
  run python3 "$DELTAS" base-check "$FEATURE" "$FEATURE/changes/decline-with-note"
  [ "$status" -eq 1 ]
  grep -qx "FR-03: base text differs from invitations.md" <<< "$output"
  refute_grep -q "FR-05\|FR-13\|invitation-responses" <<< "$output"

  # Canonizing with the stale delta is refused and changes nothing, so the
  # first change's sentence can't be silently dropped.
  local before
  before="$(cat "$FEATURE/invitations.md")"
  run python3 "$DELTAS" canonize "$FEATURE" decline-with-note --date 2026-12-15
  [ "$status" -eq 1 ]
  [ "$(cat "$FEATURE/invitations.md")" = "$before" ]
  [ -d "$FEATURE/changes/decline-with-note" ]

  # With the rebased delta, canonization runs and keeps both edits.
  run python3 "$DELTAS" canonize "$FEATURE" decline-with-note --date 2026-12-15 \
    --deltas "$FIXTURE/rebased/decline-with-note/deltas"
  [ "$status" -eq 0 ]
  grep -q "and can add a note when declining" "$FEATURE/invitations.md"
  grep -q "An expired invitation cannot be accepted." "$FEATURE/invitations.md"

  run diff -r -x log.md "$FIXTURE/expected/shared-calendars" "$FEATURE"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  rm -rf "$WORK"
}

@test "fixture: the archive keeps the ratified deltas, not the rebased one" {
  local start="$FIXTURE/start/shared-calendars/changes/decline-with-note/deltas/invitations.delta.md"
  local archived="$FIXTURE/expected/shared-calendars/changes/archive/2026-12-15-decline-with-note/deltas/invitations.delta.md"
  [ "$(sed 's/^status: stable$/status: deprecated/' "$start")" = "$(cat "$archived")" ]
  grep -q "^status: deprecated$" "$archived"
}

@test "fixture: feature logs run in date order and only append" {
  local log dates
  for log in "$FIXTURE"/*/shared-calendars/log.md; do
    dates=$(sed -n 's/^## \([0-9]\{4\}-[0-9]\{2\}-[0-9]\{2\}\)$/\1/p' "$log")
    [ -n "$dates" ]
    # One date heading per day, oldest first.
    [ "$dates" = "$(sort -u <<< "$dates")" ] || { echo "$log: date headings out of order or repeated" >&2; return 1; }
    refute_grep -qE '^## [0-9]{4}-[0-9]{2}-[0-9]{2} ' "$log"
  done
  # Canonization appends its entries: the expected log starts with the start log.
  local start="$FIXTURE/start/shared-calendars/log.md"
  [ "$(head -n "$(wc -l < "$start")" "$FIXTURE/expected/shared-calendars/log.md")" = "$(cat "$start")" ]
}

@test "fixture: expected spec holds shipped behavior in durable tense" {
  local spec="$FIXTURE/expected/shared-calendars/invitations.md"
  refute_grep -qiE '\bwill\b|\bnow\b|no longer|\bnew\b|replaces|formerly' "$spec"
}

@test "examples keep delta text in durable tense and give merged units free IDs" {
  refute_grep -rqi "can no longer be accepted" "$SCRIPT_DIR/references" "$FIXTURE"/*/*/invitations.md "$FIXTURE"/*/*/deltas "$FIXTURE"/start/shared-calendars/changes/*/deltas "$FIXTURE"/expected/shared-calendars/changes/archive/*/deltas
  grep -q 'An expired invitation cannot be accepted.' "$SCRIPT_DIR/references/changes-and-deltas.md"
  # decline-with-note took FR-13, so the merge example's units take FR-14 and FR-15.
  local merge
  merge=$(sed -n '/^### Worked example: a merge/,/^### Worked example: a dropped change/p' "$SCRIPT_DIR/references/feature-bundles.md")
  refute_grep -q 'arrive as `FR-13`\|shared-calendars FR-13' <<< "$merge"
  grep -q 'arrive as `FR-14` and `FR-15`' <<< "$merge"
  grep -q 'calendar-links FR-01 → shared-calendars FR-14; FR-02 → FR-15' <<< "$merge"
}

# --- Fixture: a feature merge ---

MERGE="$SCRIPT_DIR/tests/fixtures/feature-merge"

# Copies both features of the merge's start state into a temp features/ directory.
stage_merge() {
  WORK="$(mktemp -d)"
  cp -R "$MERGE/start/shared-calendars" "$MERGE/start/calendar-links" "$WORK/"
  FEATURE="$WORK/shared-calendars"
}

@test "merge fixture: the overlap check keys units by feature" {
  run python3 "$DELTAS" overlap "$MERGE/start/shared-calendars/changes/absorb-calendar-links" \
    "$MERGE/drafts/calendar-links--link-expiry" "$MERGE/drafts/shared-calendars--share-roles"
  [ "$status" -eq 1 ]
  # The merge removes calendar-links FR-01, which link-expiry modifies.
  # share-roles modifies shared-calendars FR-01, a different unit.
  [ "$output" = "calendar-links/FR-01: shared-calendars/absorb-calendar-links removes; calendar-links/link-expiry modifies" ]
}

@test "merge fixture: the overlap check keys changes by feature and name" {
  # Two features each have a change named link-expiry, and both modify
  # calendar-links FR-01. A change name is unique only within its feature.
  run python3 "$DELTAS" overlap "$MERGE/drafts/calendar-links--link-expiry" "$MERGE/drafts/shared-calendars--link-expiry"
  [ "$status" -eq 1 ]
  [ "$output" = "calendar-links/FR-01: calendar-links/link-expiry modifies; shared-calendars/link-expiry modifies" ]
}

@test "merge fixture: canonization applies a feature-qualified delta and deletes the emptied bundle" {
  stage_merge
  run python3 "$DELTAS" canonize "$FEATURE" absorb-calendar-links --date 2027-01-20
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  grep -qx "deleted calendar-links: no spec units remain" <<< "$output"
  [ ! -e "$WORK/calendar-links" ]
  run diff -r -x log.md "$MERGE/expected/shared-calendars" "$FEATURE"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  rm -rf "$WORK"
}

@test "merge fixture: a bundle with another live change is not deleted" {
  stage_merge
  # A ratified calendar-links change that only adds a unit overlaps with
  # nothing the merge touches, but deleting the bundle would delete it.
  mkdir -p "$WORK/calendar-links/changes/link-qr-codes/deltas"
  printf '%s\n' '# Delta: sharing.md' '' '## ADDED' '' '### FR-10' '' 'Section: Requirements' '' 'Text:' '' \
    '~~~markdown' '### FR-10 Link QR codes' '' 'An owner shows a calendar link as a QR code.' '~~~' \
    > "$WORK/calendar-links/changes/link-qr-codes/deltas/sharing.delta.md"
  local before
  before="$(snapshot "$WORK")"
  run python3 "$DELTAS" canonize "$FEATURE" absorb-calendar-links --date 2027-01-20
  [ "$status" -eq 1 ]
  [ "$output" = "calendar-links: canonizing would delete this bundle, but it holds other changes: link-qr-codes; canonize them or move them to shared-calendars first, or drop those that have not shipped" ]
  [ "$(snapshot "$WORK")" = "$before" ]
  rm -rf "$WORK"
}

@test "merge fixture: a bundle another feature's live change targets is not deleted" {
  stage_merge
  # A ratified change in a third feature adds a unit to calendar-links
  # through a feature-qualified delta. calendar-links holds no change of
  # its own, but deleting it would leave that delta with no bundle.
  mkdir -p "$WORK/event-search/changes/link-search/deltas/calendar-links"
  printf '%s\n' '# Delta: calendar-links/sharing.md' '' '## ADDED' '' '### FR-10' '' 'Section: Requirements' '' 'Text:' '' \
    '~~~markdown' '### FR-10 Link search' '' 'An owner finds a calendar link by its label.' '~~~' \
    > "$WORK/event-search/changes/link-search/deltas/calendar-links/sharing.delta.md"
  local before
  before="$(snapshot "$WORK")"
  run python3 "$DELTAS" canonize "$FEATURE" absorb-calendar-links --date 2027-01-20
  [ "$status" -eq 1 ]
  [ "$output" = "calendar-links: canonizing would delete this bundle, but changes in other features target it: event-search/link-search; canonize them or retarget their deltas to shared-calendars first, or drop those that have not shipped" ]
  [ "$(snapshot "$WORK")" = "$before" ]
  rm -rf "$WORK"
}

@test "merge fixture: the base check covers the other feature's units" {
  stage_merge
  sed -i.bak 's/the link stops working at once\./the link stops working within a minute./' "$WORK/calendar-links/sharing.md"
  rm "$WORK/calendar-links/sharing.md.bak"
  run python3 "$DELTAS" base-check "$FEATURE" "$FEATURE/changes/absorb-calendar-links"
  [ "$status" -eq 1 ]
  [ "$output" = "calendar-links/FR-02: base text differs from calendar-links/sharing.md" ]
  local before
  before="$(snapshot "$WORK")"
  run python3 "$DELTAS" canonize "$FEATURE" absorb-calendar-links --date 2027-01-20
  [ "$status" -eq 1 ]
  [ "$(snapshot "$WORK")" = "$before" ]
  rm -rf "$WORK"
}

@test "merge fixture: an ID taken in the receiving feature is refused" {
  stage_merge
  # FR-09 is free in shared-calendars until another change takes it.
  printf '%s\n' '' '### FR-09 Share notifications' '' 'A person is told when a calendar is shared with them.' >> "$FEATURE/sharing.md"
  run python3 "$DELTAS" base-check "$FEATURE" "$FEATURE/changes/absorb-calendar-links"
  [ "$status" -eq 1 ]
  [ "$output" = "FR-09: added, but sharing.md already has FR-09" ]
  rm -rf "$WORK"
}

@test "helper: a unit that moves between facets keeps its ID" {
  local work feature
  work="$(mktemp -d)"
  feature="$work/f"
  mkdir -p "$feature/changes/c/deltas"
  printf '%s\n' '# A' '' '## Requirements' '' '### FR-01 One' '' 'One.' '' '### FR-02 Two' '' 'Two.' > "$feature/a.md"
  printf '%s\n' '# B' '' '## Requirements' '' '### FR-05 Five' '' 'Five.' > "$feature/b.md"
  printf '%s\n' '# Delta: a.md' '' '## REMOVED' '' '### FR-02' '' 'Base text:' '' '~~~markdown' '### FR-02 Two' '' 'Two.' '~~~' > "$feature/changes/c/deltas/a.delta.md"
  printf '%s\n' '# Delta: b.md' '' '## ADDED' '' '### FR-02' '' 'Section: Requirements' '' 'Text:' '' '~~~markdown' '### FR-02 Two' '' 'Two.' '~~~' > "$feature/changes/c/deltas/b.delta.md"
  # A change's own move is not an overlap.
  run python3 "$DELTAS" overlap "$feature/changes/c"
  [ "$status" -eq 0 ]
  [ "$output" = "no overlap" ]
  run python3 "$DELTAS" canonize "$feature" c --date 2026-12-01
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  refute_grep -q "FR-02" "$feature/a.md"
  grep -qx "### FR-02 Two" "$feature/b.md"
  [ "$(cat "$feature/a.md" "$feature/b.md" | grep -c '^### FR-02 ')" -eq 1 ]
  rm -rf "$work"
}

@test "helper: two facets adding the same free ID are refused after all deltas apply" {
  local work feature before
  work="$(mktemp -d)"
  feature="$work/f"
  mkdir -p "$feature/changes/c/deltas"
  printf '%s\n' '# A' '' '## Requirements' '' '### FR-01 One' '' 'One.' > "$feature/a.md"
  printf '%s\n' '# B' '' '## Requirements' '' '### FR-05 Five' '' 'Five.' > "$feature/b.md"
  printf '%s\n' '# Delta: a.md' '' '## ADDED' '' '### FR-02' '' 'Section: Requirements' '' 'Text:' '' '~~~markdown' '### FR-02 Two' '' 'Two.' '~~~' > "$feature/changes/c/deltas/a.delta.md"
  printf '%s\n' '# Delta: b.md' '' '## ADDED' '' '### FR-02' '' 'Section: Requirements' '' 'Text:' '' '~~~markdown' '### FR-02 Deux' '' 'Deux.' '~~~' > "$feature/changes/c/deltas/b.delta.md"
  # Each entry alone finds FR-02 free in the current spec.
  run python3 "$DELTAS" base-check "$feature" "$feature/changes/c"
  [ "$status" -eq 0 ]
  before="$(snapshot "$work")"
  run python3 "$DELTAS" canonize "$feature" c --date 2026-12-01
  [ "$status" -eq 1 ]
  [ "$output" = "FR-02: 2 units have this ID after canonization, in a.md, b.md; IDs are unique per feature" ]
  [ "$(snapshot "$work")" = "$before" ]
  rm -rf "$work"
}

@test "changes and deltas reference requires unique unit IDs per feature after the change" {
  grep -q "Unit IDs are unique per feature after the change: with every delta applied, each ID appears once across the feature's spec documents" \
    <<< "$(joined "$SCRIPT_DIR/references/changes-and-deltas.md")"
}

@test "helper: a unit moved within a sibling bundle keeps that bundle" {
  local work q
  work="$(mktemp -d)"
  mkdir -p "$work/f/changes/c/deltas/g" "$work/g"
  q="$work/f/changes/c/deltas/g"
  printf '%s\n' '---' 'type: feature-spec-overview' '---' '' '# G' > "$work/g/g-spec.md"
  printf '%s\n' '# G log' > "$work/g/log.md"
  printf '%s\n' '# A' '' '## Requirements' > "$work/g/a.md"
  printf '%s\n' '# Z' '' '## Requirements' '' '### FR-01 One' '' 'One.' > "$work/g/z.md"
  # The addition to a.md sorts before the removal from z.md; FR-01 is the
  # bundle's only unit before and after.
  printf '%s\n' '# Delta: g/a.md' '' '## ADDED' '' '### FR-01' '' 'Section: Requirements' '' 'Text:' '' '~~~markdown' '### FR-01 One' '' 'One.' '~~~' > "$q/a.delta.md"
  printf '%s\n' '# Delta: g/z.md' '' '## REMOVED' '' '### FR-01' '' 'Base text:' '' '~~~markdown' '### FR-01 One' '' 'One.' '~~~' > "$q/z.delta.md"
  run python3 "$DELTAS" canonize "$work/f" c --date 2026-12-01
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  refute_grep -q "deleted g" <<< "$output"
  grep -qx "### FR-01 One" "$work/g/a.md"
  refute_grep -q "FR-01" "$work/g/z.md"
  rm -rf "$work"
}

# --- Fixture: a feature split ---

SPLIT="$SCRIPT_DIR/tests/fixtures/feature-split"

@test "split fixture: the promotion PR initializes the receiving bundle like a first version" {
  local overview="$SPLIT/start/calendar-links/calendar-links-spec.md"
  grep -q '^type: feature-spec-overview$' "$overview"
  refute_grep -q '^## Facets\|sharing.md' "$overview"
  [ "$(ls "$SPLIT/start/calendar-links")" = "$(printf '%s\n' calendar-links-spec.md log.md)" ]
  grep -qx -- "- \*\*Ratified:\*\* shared-calendars/split-calendar-links" "$SPLIT/start/calendar-links/log.md"
  grep -qx -- "- \*\*Ratified:\*\* split-calendar-links" "$SPLIT/start/shared-calendars/log.md"
  grep -q "the split moves FR-03 and FR-04 to a new feature, calendar-links" "$SPLIT/start/shared-calendars/log.md"
}

@test "split fixture: canonization completes the receiving bundle" {
  WORK="$(mktemp -d)"
  cp -R "$SPLIT/start/shared-calendars" "$SPLIT/start/calendar-links" "$WORK/"
  run python3 "$DELTAS" canonize "$WORK/shared-calendars" split-calendar-links --date 2027-03-10
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  for f in shared-calendars calendar-links; do
    run diff -r -x log.md "$SPLIT/expected/$f" "$WORK/$f"
    [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  done
  rm -rf "$WORK"
}

@test "a split's receiving overview links the owning feature's archived change, not its own archive" {
  local tmpl="$SCRIPT_DIR/templates/documents/feature-spec-overview.md.tmpl"
  grep -q 'Link `changes/archive/` only when this bundle has one' <<< "$(joined "$tmpl")"
  grep -q "a split's receiving bundle links the owning feature's archived change instead" <<< "$(joined "$tmpl")"
  refute_grep -qF '(changes/archive/)' "$SPLIT/start/calendar-links/calendar-links-spec.md" "$SPLIT/expected/calendar-links/calendar-links-spec.md"
  grep -q '(../shared-calendars/changes/archive/2027-03-10-split-calendar-links/)' "$SPLIT/expected/calendar-links/calendar-links-spec.md"
}

@test "split fixture: a split into a feature its promotion PR did not initialize is refused" {
  WORK="$(mktemp -d)"
  cp -R "$SPLIT/start/shared-calendars" "$WORK/"
  local before
  before="$(snapshot "$WORK")"
  run python3 "$DELTAS" canonize "$WORK/shared-calendars" split-calendar-links --date 2027-03-10
  [ "$status" -eq 1 ]
  grep -qx "calendar-links: the receiving bundle is missing its overview or log; the promotion PR initializes it like a first version" <<< "$output"
  [ "$(snapshot "$WORK")" = "$before" ]
  rm -rf "$WORK"
}

@test "dropping a split's owning change deletes the receiving bundle it created" {
  local text tmpl="$SCRIPT_DIR/templates/documents/lineage-log.md.tmpl"
  text=$(joined "$SCRIPT_DIR/references/feature-bundles.md")
  grep -q "Dropping the owning change also deletes a receiving bundle its promotion PR created, when that bundle holds no other change and no shipped content" <<< "$text"
  grep -q "The Dropped change entry names the deleted bundle under Removed" <<< "$text"
  grep -qx -- "  - Removed: \`features/<new feature-id>/\`, the receiving bundle the change's promotion PR created, last present in commit <sha>" "$tmpl"
}

@test "archive is a reserved change name, refused at promotion" {
  local naming
  naming=$(sed -n '/^## Naming/,/^## Change directory/p' "$SCRIPT_DIR/references/changes-and-deltas.md" | tr -s '\n ' '  ')
  grep -q "\`archive\` is reserved" <<< "$naming"
  grep -qF 'features/{feature}/changes/archive/' <<< "$naming"
  grep -q "the change is named \`archive\`" "$SCRIPT_DIR/references/ratification.md"
  grep '^1\. \*\*Collision check\.\*\*' "$SCRIPT_DIR/references/ratification.md" | grep -q "the change is named \`archive\`"
}

@test "dropping a ratified change restores the app-local scenario files its promotion PR revised, guarded like a deferral" {
  local deltas bundles tmpl="$SCRIPT_DIR/templates/documents/lineage-log.md.tmpl"
  deltas=$(joined "$SCRIPT_DIR/references/changes-and-deltas.md")
  bundles=$(joined "$SCRIPT_DIR/references/feature-bundles.md")
  grep -q "Dropping a Ratified change undoes its app-local edits in the drop PR" <<< "$deltas"
  grep -q "restores each revised file from its recorded base text and deletes each file the change added" <<< "$deltas"
  grep -q "the drop PR refuses that file and the maintainer reconciles it" <<< "$deltas"
  grep -q "removing only the dropped change's edits" <<< "$deltas"
  grep -q "the drop PR also restores the app-local scenario files" <<< "$bundles"
  sed -n '/^### Worked example: a dropped change/,$p' "$SCRIPT_DIR/references/feature-bundles.md" | grep -q "  - Restored: \`apps/web/docs/features/shared-calendars/scenarios/"
  grep -q "  - Restored: \`<app-local scenario path>\`" "$tmpl"
}

@test "a split's promotion PR initializes the receiving bundle and both logs record the split" {
  local text
  text=$(joined "$SCRIPT_DIR/references/feature-bundles.md")
  grep -q "When a change's feature-qualified deltas target a feature that does not exist yet, its promotion PR initializes that bundle like a first version" <<< "$text"
  grep -q "a Ratified entry naming the owning change" <<< "$text"
  grep -q "The promotion PR also adds a Feature split entry to the lineage log" <<< "$text"
  grep -q "tests/fixtures/feature-split/" <<< "$text"
}

# --- Fixture: a feature's first version ---

FIRST="$SCRIPT_DIR/tests/fixtures/first-version"

@test "first-version fixture: ratification leaves a metadata-only overview" {
  local overview="$FIRST/start/shared-calendars/shared-calendars-spec.md"
  grep -q '^type: feature-spec-overview$' "$overview"
  grep -q '^status: stable$' "$overview"
  # No behavior claims and no links to facets, stories or scenarios that don't exist yet.
  refute_grep -q '^## Facets\|^## Stories and scenarios\|invitations.md\|stories/\|scenarios/' "$overview"
  [ "$(grep -v '^$' "$overview" | sed -n '/^# /,$p' | sed -n 2p)" = "## History" ]
}

@test "first-version fixture: canonization writes the facet's front matter and the complete overview" {
  WORK="$(mktemp -d)"
  cp -R "$FIRST/start/shared-calendars" "$WORK/"
  run python3 "$DELTAS" canonize "$WORK/shared-calendars" event-invitations --date 2026-09-14
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  run diff -r -x log.md "$FIRST/expected/shared-calendars" "$WORK/shared-calendars"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  rm -rf "$WORK"
}

# Copies the first version's start state and writes reconciled deltas that
# defer the reminders facet but keep the overview's DOCUMENT text as ratified.
stage_partial_first_version() {
  WORK="$(mktemp -d)"
  cp -R "$FIRST/start/shared-calendars" "$WORK/"
  FEATURE="$WORK/shared-calendars"
  mkdir -p "$WORK/unreconciled"
  cp "$FEATURE/changes/event-invitations/deltas/invitations.delta.md" \
    "$FEATURE/changes/event-invitations/deltas/shared-calendars-spec.delta.md" "$WORK/unreconciled/"
}

@test "first-version fixture: a deferred facet's DOCUMENT text is not published" {
  stage_partial_first_version
  local before
  before="$(snapshot "$WORK")"
  # The overview's DOCUMENT text still describes the deferred reminders.
  run python3 "$DELTAS" canonize "$FEATURE" event-invitations --date 2026-09-14 --deltas "$WORK/unreconciled"
  [ "$status" -eq 1 ]
  grep -qx "shared-calendars-spec.md: DOCUMENT links reminders.md, which does not resolve after canonization; reconcile the DOCUMENT text with what shipped" <<< "$output"
  [ "$(snapshot "$WORK")" = "$before" ]
  rm -rf "$WORK"
}

@test "first-version fixture: a partly shipped first version publishes only what shipped" {
  stage_partial_first_version
  run python3 "$DELTAS" canonize "$FEATURE" event-invitations --date 2026-09-14 --deltas "$FIRST/reconciled-partial/deltas"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  grep -qx "deferred: scenarios/event-reminders.feature stays in changes/archive/2026-09-14-event-invitations" <<< "$output"
  [ ! -e "$FEATURE/reminders.md" ]
  [ ! -e "$FEATURE/scenarios/event-reminders.feature" ]
  refute_grep -rqi "remind" "$FEATURE/shared-calendars-spec.md" "$FEATURE/invitations.md" "$FEATURE/scenarios" "$FEATURE/stories"
  [ -f "$FEATURE/changes/archive/2026-09-14-event-invitations/scenarios/event-reminders.feature" ]
  [ -f "$FEATURE/changes/archive/2026-09-14-event-invitations/deltas/reminders.delta.md" ]
  grep -q "^| \[Invitations\](./invitations.md) |" "$FEATURE/shared-calendars-spec.md"
  rm -rf "$WORK"
}

@test "first-version fixture: a ./ link to a deferred facet is refused" {
  stage_partial_first_version
  mkdir -p "$WORK/dot-link"
  cp "$FIRST/reconciled-partial/deltas/"*.delta.md "$WORK/dot-link/"
  # Put the deferred Reminders row back, written with a ./ prefix.
  sed -i.bak '/^| \[Invitations\]/a\
| [Reminders](./reminders.md) | How invitees who accepted are reminded of the event | FR |
' "$WORK/dot-link/shared-calendars-spec.delta.md"
  rm "$WORK/dot-link/shared-calendars-spec.delta.md.bak"
  grep -q '(./reminders.md)' "$WORK/dot-link/shared-calendars-spec.delta.md"
  local before
  before="$(snapshot "$WORK")"
  run python3 "$DELTAS" canonize "$FEATURE" event-invitations --date 2026-09-14 --deltas "$WORK/dot-link"
  [ "$status" -eq 1 ]
  [ "$output" = "shared-calendars-spec.md: DOCUMENT links ./reminders.md, which does not resolve after canonization; reconcile the DOCUMENT text with what shipped" ]
  [ "$(snapshot "$WORK")" = "$before" ]
  rm -rf "$WORK"
}

@test "first-version fixture: a reference-style link to a deferred facet is refused" {
  stage_partial_first_version
  mkdir -p "$WORK/ref-link"
  cp "$FIRST/reconciled-partial/deltas/invitations.delta.md" "$WORK/ref-link/"
  # Put the deferred Reminders row back as a reference-style link.
  awk '{ print }
    /^\| \[Invitations\]/ { print "| [Reminders][facet] | How invitees who accepted are reminded of the event | FR |" }
    /^- Platform-level scenarios:/ { print ""; print "[facet]: ./reminders.md" }' \
    "$FIRST/reconciled-partial/deltas/shared-calendars-spec.delta.md" > "$WORK/ref-link/shared-calendars-spec.delta.md"
  grep -qx '\[facet\]: ./reminders.md' "$WORK/ref-link/shared-calendars-spec.delta.md"
  local before
  before="$(snapshot "$WORK")"
  run python3 "$DELTAS" canonize "$FEATURE" event-invitations --date 2026-09-14 --deltas "$WORK/ref-link"
  [ "$status" -eq 1 ]
  [ "$output" = "shared-calendars-spec.md: DOCUMENT links ./reminders.md, which does not resolve after canonization; reconcile the DOCUMENT text with what shipped" ]
  [ "$(snapshot "$WORK")" = "$before" ]
  rm -rf "$WORK"
}

# Prints an overview delta that rewrites the document in $1 as the text in $2.
overview_rewrite() {
  printf '%s\n' '---' 'type: delta' 'title: Overview delta' 'description: The overview rewritten.' 'status: stable' '---' '' \
    '# Delta: shared-calendars-spec.md' '' '## DOCUMENT' '' 'Base text:' '' '~~~markdown'
  cat "$1"
  printf '%s\n' '~~~' '' 'New text:' '' '~~~markdown'
  cat "$2"
  printf '%s\n' '~~~'
}

@test "first-version fixture: DOCUMENT text may link an existing facet the change does not write" {
  stage_partial_first_version
  run python3 "$DELTAS" canonize "$FEATURE" event-invitations --date 2026-09-14 --deltas "$FIRST/reconciled-partial/deltas"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  # The deferred reminders ship later as their own change. Its overview
  # rewrite links invitations.md, which exists and which it leaves alone.
  local archived="$FEATURE/changes/archive/2026-09-14-event-invitations" change="$FEATURE/changes/event-reminders"
  mkdir -p "$change/deltas" "$change/scenarios"
  cp "$archived/scenarios/event-reminders.feature" "$change/scenarios/"
  sed 's/^status: deprecated$/status: stable/' "$archived/deltas/reminders.delta.md" > "$change/deltas/reminders.delta.md"
  sed 's#(reminders.md)#(./notifications.md)#' "$FIRST/expected/shared-calendars/shared-calendars-spec.md" > "$WORK/broken.md"
  overview_rewrite "$FEATURE/shared-calendars-spec.md" "$WORK/broken.md" > "$change/deltas/shared-calendars-spec.delta.md"
  run python3 "$DELTAS" canonize "$FEATURE" event-reminders --date 2026-10-01
  [ "$status" -eq 1 ]
  [ "$output" = "shared-calendars-spec.md: DOCUMENT links ./notifications.md, which does not resolve after canonization; reconcile the DOCUMENT text with what shipped" ]
  sed 's#(reminders.md)#(./reminders.md)#' "$FIRST/expected/shared-calendars/shared-calendars-spec.md" > "$WORK/fixed.md"
  overview_rewrite "$FEATURE/shared-calendars-spec.md" "$WORK/fixed.md" > "$change/deltas/shared-calendars-spec.delta.md"
  run python3 "$DELTAS" canonize "$FEATURE" event-reminders --date 2026-10-01
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  grep -q "^| \[Invitations\](invitations.md) |" "$FEATURE/shared-calendars-spec.md"
  [ -f "$FEATURE/reminders.md" ]
  [ -f "$FEATURE/scenarios/event-reminders.feature" ]
  rm -rf "$WORK"
}

@test "DOCUMENT links resolve against the bundle as it will be after canonization" {
  local text
  text=$(joined "$SCRIPT_DIR/references/changes-and-deltas.md")
  grep -q 'Canonization resolves every relative link in `DOCUMENT` text, including `./` forms, against the bundle as it will be after canonization, and refuses a link that does not resolve' <<< "$text"
  grep -q "A link to an existing document the change leaves alone resolves" <<< "$text"
  grep -q "The rule covers reference-style links: each link reference definition's target resolves the same way" <<< "$text"
  grep -q "or to an app-local scenario file the deferral deletes, does not" <<< "$text"
  refute_grep -q "it does not write" <<< "$text"
}

@test "helper: units for a missing document without a DOCUMENT entry are refused" {
  WORK="$(mktemp -d)"
  cp -R "$FIRST/start/shared-calendars" "$WORK/"
  local delta="$WORK/shared-calendars/changes/event-invitations/deltas/invitations.delta.md"
  # Drop the DOCUMENT section: the facet would be written without front matter.
  sed -i.bak '/^## DOCUMENT$/,/^## ADDED$/{/^## ADDED$/!d;}' "$delta"
  rm "$delta.bak"
  local before
  before="$(snapshot "$WORK")"
  run python3 "$DELTAS" canonize "$WORK/shared-calendars" event-invitations --date 2026-09-14
  [ "$status" -eq 1 ]
  grep -qx "invitations.md: the document does not exist, and the delta has no DOCUMENT entry to write it" <<< "$output"
  [ "$(snapshot "$WORK")" = "$before" ]
  rm -rf "$WORK"
}

@test "first versions: ratification writes a metadata-only overview and canonization completes the bundle" {
  local text tmpl="$SCRIPT_DIR/templates/documents/feature-spec-overview.md.tmpl"
  text=$(joined "$SCRIPT_DIR/references/feature-bundles.md")
  grep -q "the promotion PR writes a metadata-only feature overview" <<< "$text"
  grep -q "canonization writes the complete shipped overview" <<< "$text"
  # A first change can be Shipped while the overview is still metadata-only.
  refute_grep -q "because none of the feature's behavior has shipped" <<< "$text"
  grep -q "That holds while the change is Ratified and after it ships" <<< "$text"
  grep -q "Until the feature's first change is canonized, it is metadata-only" <<< "$(joined "$SCRIPT_DIR/CONTEXT.md")"
  grep -q '^## DOCUMENT$' "$SCRIPT_DIR/templates/documents/delta.md.tmpl"
  grep -qE '^\| `DOCUMENT` \|' "$SCRIPT_DIR/references/changes-and-deltas.md"
  grep -q "metadata-only" "$tmpl"
}

@test "canonization reconciles DOCUMENT text with what shipped" {
  local text
  text=$(joined "$SCRIPT_DIR/references/changes-and-deltas.md")
  grep -q "their text is reconciled like a changed unit, with the maintainer's approval" <<< "$text"
  grep -q "links to deferred facet specs, stories or scenarios are removed" <<< "$text"
  grep -q 'accounts for each requirement, scenario and `DOCUMENT` entry' <<< "$text"
  grep -q "the \`DOCUMENT\` text is reconciled too" <<< "$(joined "$SCRIPT_DIR/references/feature-bundles.md")"
}

# --- App-local scenario files ---

# Builds a repository whose feature f has a shipped change c. Before c, the
# app had one scenario file, quick-reply.feature; c revised it in place and
# added drag-reschedule.feature. PROMOTED is the promotion PR's merge commit;
# its first parent holds the files as they stood before promotion.
# $1 lists the app-local entries the reconciled deltas keep: "all" or "none".
# With $2 "stale", another change revised quick-reply.feature after c recorded
# its base text and merged before c's promotion PR.
stage_app_local() {
  WORK="$(mktemp -d)"
  FEATURE="$WORK/docs/product/features/f"
  APP="apps/web/docs/features/f/scenarios"
  mkdir -p "$FEATURE" "$WORK/$APP"
  printf '%s\n' '# F' '' '## Requirements' '' '### FR-01 One' '' 'One.' > "$FEATURE/a.md"
  BASE="$(printf '%s\n' 'Feature: Quick reply' '' '  Scenario: Reply from a notification' '    When I reply from a notification' '    Then the reply is sent')"
  if [ "${2:-}" = stale ]; then
    printf '%s\n' "$BASE" '' '  Scenario: Reply with a sticker' '    When I reply with a sticker' '    Then the sticker is sent' > "$WORK/$APP/quick-reply.feature"
  else
    printf '%s\n' "$BASE" > "$WORK/$APP/quick-reply.feature"
  fi
  git -C "$WORK" init -q
  git -C "$WORK" add -A
  git -C "$WORK" -c user.name=t -c user.email=t@example.invalid commit --no-gpg-sign -qm "before promotion"
  mkdir -p "$FEATURE/changes/c/deltas" "$WORK/reconciled"
  printf '%s\n' "$BASE" '' '  Scenario: Reply with an emoji' '    When I reply with an emoji' '    Then the emoji is sent' > "$WORK/$APP/quick-reply.feature"
  printf '%s\n' 'Feature: Drag to reschedule' '' '  Scenario: Drag an event' '    When I drag an event to another day' '    Then it moves to that day' > "$WORK/$APP/drag-reschedule.feature"
  local added
  added="$(printf '%s\n' '# Delta: a.md' '' '## ADDED' '' '### FR-02' '' 'Section: Requirements' '' 'Text:' '' '~~~markdown' '### FR-02 Two' '' 'Two.' '~~~')"
  local entries
  entries="$(printf '%s\n' '' '## App-local scenario files' '' "### $APP/quick-reply.feature" '' 'Base text:' '' '~~~gherkin' "$BASE" '~~~' '' "### $APP/drag-reschedule.feature")"
  printf '%s\n%s\n' "$added" "$entries" > "$FEATURE/changes/c/deltas/a.delta.md"
  if [ "$1" = all ]; then
    printf '%s\n%s\n' "$added" "$entries" > "$WORK/reconciled/a.delta.md"
  else
    printf '%s\n' "$added" > "$WORK/reconciled/a.delta.md"
  fi
  git -C "$WORK" add -A
  git -C "$WORK" -c user.name=t -c user.email=t@example.invalid commit --no-gpg-sign -qm promote
  PROMOTED="$(git -C "$WORK" rev-parse HEAD)"
}

@test "helper: shipped app-local scenario files stay as the promotion PR left them" {
  stage_app_local all
  local before
  before="$(cat "$WORK/$APP/quick-reply.feature" "$WORK/$APP/drag-reschedule.feature")"
  run python3 "$DELTAS" canonize "$FEATURE" c --date 2026-12-01 --deltas "$WORK/reconciled"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  [ "$(cat "$WORK/$APP/quick-reply.feature" "$WORK/$APP/drag-reschedule.feature")" = "$before" ]
  rm -rf "$WORK"
}

@test "helper: deferred app-local scenario files are restored from their base text" {
  stage_app_local none
  run python3 "$DELTAS" canonize "$FEATURE" c --date 2026-12-01 --deltas "$WORK/reconciled" --repo "$WORK" --promoted "$PROMOTED"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  grep -qx "deferred: $APP/quick-reply.feature restored to its base text" <<< "$output"
  grep -qx "deferred: $APP/drag-reschedule.feature removed; the change added it" <<< "$output"
  [ "$(cat "$WORK/$APP/quick-reply.feature")" = "$BASE" ]
  [ ! -e "$WORK/$APP/drag-reschedule.feature" ]
  grep -qx "### FR-02 Two" "$FEATURE/a.md"
  rm -rf "$WORK"
}

@test "helper: a deferred app-local scenario file another change has edited is refused" {
  stage_app_local none
  printf '%s\n' '' '  Scenario: Reply offline' '    When I reply while offline' '    Then the reply is sent when I reconnect' >> "$WORK/$APP/quick-reply.feature"
  git -C "$WORK" -c user.name=t -c user.email=t@example.invalid commit --no-gpg-sign -qam "another change"
  local before
  before="$(snapshot "$WORK/docs"; snapshot "$WORK/apps")"
  run python3 "$DELTAS" canonize "$FEATURE" c --date 2026-12-01 --deltas "$WORK/reconciled" --repo "$WORK" --promoted "$PROMOTED"
  [ "$status" -eq 1 ]
  [ "$output" = "$APP/quick-reply.feature: changed since the promotion PR merged; the maintainer reconciles the deferral" ]
  [ "$(snapshot "$WORK/docs"; snapshot "$WORK/apps")" = "$before" ]
  rm -rf "$WORK"
}

@test "helper: a deferral whose base text predates the file before promotion is refused" {
  stage_app_local none stale
  local before
  before="$(snapshot "$WORK/docs"; snapshot "$WORK/apps")"
  run python3 "$DELTAS" canonize "$FEATURE" c --date 2026-12-01 --deltas "$WORK/reconciled" --repo "$WORK" --promoted "$PROMOTED"
  [ "$status" -eq 1 ]
  [ "$output" = "$APP/quick-reply.feature: the recorded base text differs from the file before the promotion PR merged; the maintainer reconciles the deferral" ]
  [ "$(snapshot "$WORK/docs"; snapshot "$WORK/apps")" = "$before" ]
  rm -rf "$WORK"
}

# Prints a delta that writes feature f's overview, linking the path in $1.
overview_linking() {
  printf '%s\n' '# Delta: f-spec.md' '' '## DOCUMENT' '' 'Text:' '' '~~~markdown' '---' 'type: feature-spec-overview' \
    'title: F' 'description: F.' 'status: stable' '---' '' '# F' '' "Web scenarios: [scenario]($1)" '~~~'
}

@test "helper: a DOCUMENT link to an app-local scenario file the deferral deletes is refused" {
  stage_app_local none
  local link="../../../../apps/web/docs/features/f/scenarios"
  overview_linking "$link/drag-reschedule.feature" > "$WORK/reconciled/f-spec.delta.md"
  local before
  before="$(snapshot "$WORK/docs"; snapshot "$WORK/apps")"
  run python3 "$DELTAS" canonize "$FEATURE" c --date 2026-12-01 --deltas "$WORK/reconciled" --repo "$WORK" --promoted "$PROMOTED"
  [ "$status" -eq 1 ]
  [ "$output" = "f-spec.md: DOCUMENT links $link/drag-reschedule.feature, which does not resolve after canonization; reconcile the DOCUMENT text with what shipped" ]
  [ "$(snapshot "$WORK/docs"; snapshot "$WORK/apps")" = "$before" ]
  # A file the deferral restores still resolves.
  overview_linking "$link/quick-reply.feature" > "$WORK/reconciled/f-spec.delta.md"
  run python3 "$DELTAS" canonize "$FEATURE" c --date 2026-12-01 --deltas "$WORK/reconciled" --repo "$WORK" --promoted "$PROMOTED"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  [ -f "$FEATURE/f-spec.md" ]
  rm -rf "$WORK"
}

@test "app-local scenario files are listed by path with base text in the delta and in the readiness checklist" {
  local text req
  text=$(joined "$SCRIPT_DIR/references/changes-and-deltas.md")
  grep -q 'An entry for a file the change revises holds `Base text:` with the file as it stood before the change' <<< "$text"
  grep -q "the canonization PR restores it from the recorded base text, or deletes a file the change added" <<< "$text"
  grep -q "if another change has edited it since, canonization refuses and the maintainer reconciles the file" <<< "$text"
  grep -q "At promotion, the recorded base text equals the file as it stood immediately before the promotion PR merged, at the merge commit's first parent" <<< "$text"
  grep -q "canonization refuses a deferral whose recorded base text differs from the file at the merge commit's first parent" <<< "$text"
  req=$(joined "$SCRIPT_DIR/references/requirements.md")
  grep -q 'Every story and scenario file the change adds or revises in the feature bundle has a whole-file entry' <<< "$req"
  grep -q 'Every app-local scenario file the change adds or changes is listed by path under `## App-local scenario files`, with its base text when the file existed before the change' <<< "$req"
  grep -q '^Base text:$' <<< "$(sed -n '/^## App-local scenario files$/,$p' "$SCRIPT_DIR/templates/documents/delta.md.tmpl")"
  grep -q "the canonization PR restores it from that base text, or deletes it when the change added it and there is no base to restore" <<< "$(joined "$SCRIPT_DIR/references/bdd-scenarios.md")"
}

# --- Delta helper edge cases ---

@test "helper: removing a unit needs matching base text, and an added ID must be free" {
  local work feature change
  work="$(mktemp -d)"
  feature="$work/f"
  change="$feature/changes/c"
  mkdir -p "$change/deltas"
  printf '%s\n' '---' 'type: feature-spec-facet' 'title: A' 'description: A.' 'status: stable' '---' '' '# A' '' '## Requirements' '' '### FR-01 One' '' 'One.' '' '### FR-02 Two' '' 'Two.' > "$feature/a.md"
  printf '%s\n' '---' 'type: delta' 'title: d' 'description: d.' 'status: stable' '---' '' '# Delta: a.md' '' '## REMOVED' '' '### FR-02' '' 'Base text:' '' '~~~markdown' '### FR-02 Two' '' 'Two.' '~~~' > "$change/deltas/a.delta.md"

  run python3 "$DELTAS" canonize "$feature" c --date 2026-12-01
  [ "$status" -eq 0 ]
  refute_grep -q "FR-02" "$feature/a.md"
  grep -q "^### FR-01 One$" "$feature/a.md"
  [ -d "$feature/changes/archive/2026-12-01-c" ]

  mkdir -p "$feature/changes/d/deltas"
  printf '%s\n' '# Delta: a.md' '' '## ADDED' '' '### FR-01' '' 'Section: Requirements' '' 'Text:' '' '~~~markdown' '### FR-01 Clash' '' 'Clash.' '~~~' > "$feature/changes/d/deltas/a.delta.md"
  run python3 "$DELTAS" base-check "$feature" "$feature/changes/d"
  [ "$status" -eq 1 ]
  grep -qx "FR-01: added, but a.md already has FR-01" <<< "$output"
  rm -rf "$work"
}

@test "helper: unterminated front matter is bad input, not a crash" {
  local work feature
  work="$(mktemp -d)"
  feature="$work/f"
  mkdir -p "$feature/changes/c/deltas"
  printf '%s\n' '# A' '' '## Requirements' '' '### FR-01 One' '' 'One.' > "$feature/a.md"
  printf '%s\n' '---' 'type: delta' 'title: d' '' '# Delta: a.md' '' '## REMOVED' '' '### FR-01' '' 'Base text:' '' '~~~markdown' '### FR-01 One' '' 'One.' '~~~' > "$feature/changes/c/deltas/a.delta.md"
  run python3 "$DELTAS" base-check "$feature" "$feature/changes/c"
  [ "$status" -eq 2 ]
  grep -q "a.delta.md: front matter opens with '---' but has no closing '---' line" <<< "$output"
  refute_grep -q "Traceback" <<< "$output"
  rm -rf "$work"
}

@test "helper: an empty ADDED text is refused by the heading check" {
  local work feature
  work="$(mktemp -d)"
  feature="$work/f"
  mkdir -p "$feature/changes/c/deltas"
  printf '%s\n' '# A' '' '## Requirements' '' '### FR-01 One' '' 'One.' > "$feature/a.md"
  printf '%s\n' '# Delta: a.md' '' '## ADDED' '' '### FR-02' '' 'Section: Requirements' '' 'Text:' '' '~~~markdown' '~~~' > "$feature/changes/c/deltas/a.delta.md"
  run python3 "$DELTAS" base-check "$feature" "$feature/changes/c"
  [ "$status" -eq 2 ]
  grep -q "a.delta.md: text for FR-02 does not start with its heading" <<< "$output"
  refute_grep -q "Traceback" <<< "$output"
  rm -rf "$work"
}

@test "helper: a delta with only whole-file units writes no facet" {
  local work feature
  work="$(mktemp -d)"
  feature="$work/f"
  mkdir -p "$feature/changes/c/deltas" "$feature/changes/c/scenarios"
  printf '%s\n' '# A' '' '## Requirements' '' '### FR-01 One' '' 'One.' > "$feature/a.md"
  printf '%s\n' 'Feature: Extra' '' '  Scenario: Extra' '    Given one' '    Then two' > "$feature/changes/c/scenarios/extra.feature"
  printf '%s\n' '# Delta: extra.md' '' '## ADDED' '' '### scenarios/extra.feature' > "$feature/changes/c/deltas/extra.delta.md"
  run python3 "$DELTAS" canonize "$feature" c --date 2026-12-01
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  [ -f "$feature/scenarios/extra.feature" ]
  [ ! -e "$feature/extra.md" ]
  rm -rf "$work"
}

@test "helper: a reserved index.md or log.md is never a file unit" {
  local work feature name
  for name in stories/index.md scenarios/index.md stories/log.md; do
    work="$(mktemp -d)"
    feature="$work/f"
    mkdir -p "$feature/changes/c/deltas" "$feature/changes/c/stories" "$feature/changes/c/scenarios"
    printf '%s\n' '# A' '' '## Requirements' '' '### FR-01 One' '' 'One.' > "$feature/a.md"
    printf '%s\n' '* listing' > "$feature/changes/c/$name"
    printf '%s\n' '# Delta: extra.md' '' '## ADDED' '' "### $name" > "$feature/changes/c/deltas/extra.delta.md"
    run python3 "$DELTAS" canonize "$feature" c --date 2026-12-01
    echo "$output"
    [ "$status" -ne 0 ] || { echo "$name accepted as a unit" >&2; rm -rf "$work"; return 1; }
    [[ "$output" == *"entry '$name' is a reserved OKF file, not a file unit"* ]] || { rm -rf "$work"; return 1; }
    [ ! -e "$feature/$name" ]
    rm -rf "$work"
  done
}

@test "helper: a delta never targets a reserved index.md or log.md" {
  local work feature name
  for name in log index; do
    work="$(mktemp -d)"
    feature="$work/f"
    mkdir -p "$feature/changes/c/deltas"
    printf '%s\n' '# A' '' '## Requirements' '' '### FR-01 One' '' 'One.' > "$feature/a.md"
    printf '%s\n' '# F log' '' '## 2026-11-01' '' '- Ratified.' > "$feature/$name.md"
    cp "$feature/$name.md" "$work/before"
    # A whole-document rewrite whose base text matches the file.
    { printf '%s\n' "# Delta: $name.md" '' '## DOCUMENT' '' 'Base text:' '' '~~~markdown'
      cat "$feature/$name.md"
      printf '%s\n' '~~~' '' 'New text:' '' '~~~markdown' '---' 'type: feature-spec-facet' \
        'title: Overwrite' 'description: Overwrite.' 'status: stable' '---' '' '# Overwrite' '~~~'
    } > "$feature/changes/c/deltas/$name.delta.md"
    run python3 "$DELTAS" canonize "$feature" c --date 2026-12-01
    echo "$output"
    [ "$status" -ne 0 ] || { echo "$name.delta.md accepted" >&2; rm -rf "$work"; return 1; }
    [[ "$output" == *"$name.delta.md: targets $name.md, a reserved OKF file, not a facet spec"* ]] \
      || { rm -rf "$work"; return 1; }
    cmp -s "$work/before" "$feature/$name.md" || { echo "$name.md changed" >&2; rm -rf "$work"; return 1; }
    rm -rf "$work"
  done
}

@test "helper: editing one unit keeps blank lines inside another" {
  local work feature before
  work="$(mktemp -d)"
  feature="$work/f"
  mkdir -p "$feature/changes/c/deltas"
  # FR-01's fenced example holds two blank lines in a row, which are part
  # of its literal text and of any base text recorded for it.
  printf '%s\n' '# A' '' '## Requirements' '' '### FR-01 One' '' '~~~text' 'first' '' '' 'second' '~~~' '' '### FR-02 Two' '' 'Two.' '' '### FR-03 Three' '' 'Three.' > "$feature/a.md"
  before="$(sed -n '/^### FR-01/,/^### FR-02/p' "$feature/a.md")"
  printf '%s\n' '# Delta: a.md' '' '## MODIFIED' '' '### FR-02' '' 'Base text:' '' '~~~markdown' '### FR-02 Two' '' 'Two.' '~~~' '' \
    'New text:' '' '~~~markdown' '### FR-02 Two' '' 'Two, revised.' '~~~' '' '## REMOVED' '' '### FR-03' '' 'Base text:' '' '~~~markdown' '### FR-03 Three' '' 'Three.' '~~~' \
    > "$feature/changes/c/deltas/a.delta.md"
  run python3 "$DELTAS" canonize "$feature" c --date 2026-12-01
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  [ "$(sed -n '/^### FR-01/,/^### FR-02/p' "$feature/a.md")" = "$before" ]
  [ "$(cat "$feature/a.md")" = "$(printf '%s\n' '# A' '' '## Requirements' '' '### FR-01 One' '' '~~~text' 'first' '' '' 'second' '~~~' '' '### FR-02 Two' '' 'Two, revised.')" ]
  rm -rf "$work"
}

@test "helper: a stale whole-file base text is refused and changes nothing" {
  stage_fixture
  # The shipped scenario file drifts after decline-with-note recorded it as base text.
  printf '%s\n' '' '  Scenario: An organizer can resend an invitation' '    Given I invited someone to an event' '    When I resend the invitation' '    Then they receive it again' \
    >> "$FEATURE/scenarios/invitation-responses.feature"
  local before
  before="$(snapshot "$WORK")"
  run python3 "$DELTAS" canonize "$FEATURE" decline-with-note --date 2026-12-15
  [ "$status" -eq 1 ]
  grep -qx "scenarios/invitation-responses.feature: base text differs from the feature root" <<< "$output"
  [ "$(snapshot "$WORK")" = "$before" ]
  rm -rf "$WORK"
}

@test "helper: a stale removal is refused and changes nothing" {
  local work feature before
  work="$(mktemp -d)"
  feature="$work/f"
  mkdir -p "$feature/changes/c/deltas"
  printf '%s\n' '---' 'type: feature-spec-facet' 'title: A' 'description: A.' 'status: stable' '---' '' '# A' '' '## Requirements' '' '### FR-01 One' '' 'One.' '' '### FR-02 Two' '' 'Two, revised after the delta was written.' > "$feature/a.md"
  printf '%s\n' '# Delta: a.md' '' '## REMOVED' '' '### FR-02' '' 'Base text:' '' '~~~markdown' '### FR-02 Two' '' 'Two.' '~~~' > "$feature/changes/c/deltas/a.delta.md"
  before="$(snapshot "$work")"
  run python3 "$DELTAS" canonize "$feature" c --date 2026-12-01
  [ "$status" -eq 1 ]
  grep -qx "FR-02: base text differs from a.md" <<< "$output"
  [ "$(snapshot "$work")" = "$before" ]
  rm -rf "$work"
}

# Writes invite-expiry's deltas as reconciled at canonization, through a
# sed script, to $WORK/reconciled.
reconcile_invite_expiry() {
  mkdir -p "$WORK/reconciled"
  sed "$1" "$FEATURE/changes/invite-expiry/deltas/invitations.delta.md" > "$WORK/reconciled/invitations.delta.md"
}

@test "helper: a deferred scenario file stays out of the feature root" {
  stage_fixture
  # The accounting defers the expiry scenarios: the reconciled delta drops the file.
  reconcile_invite_expiry '/^### scenarios\/invitation-expiry.feature$/d'
  run python3 "$DELTAS" canonize "$FEATURE" invite-expiry --date 2026-12-01 --deltas "$WORK/reconciled"
  [ "$status" -eq 0 ]
  grep -qx "deferred: scenarios/invitation-expiry.feature stays in changes/archive/2026-12-01-invite-expiry" <<< "$output"
  [ ! -e "$FEATURE/scenarios/invitation-expiry.feature" ]
  [ -f "$FEATURE/changes/archive/2026-12-01-invite-expiry/scenarios/invitation-expiry.feature" ]
  [ -f "$FEATURE/stories/US-007-invitation-expiry.md" ]
  rm -rf "$WORK"
}

@test "helper: a file with shipped and deferred scenarios is split at canonization" {
  stage_fixture
  # Only the first scenario shipped. The reconciled entry carries the shipped part.
  reconcile_invite_expiry '/^### scenarios\/invitation-expiry.feature$/a\
\
Text:\
\
~~~gherkin\
# Traces: US-007\
Feature: Invitation expiry\
  An unanswered invitation expires after 14 days.\
\
  Scenario: An unanswered invitation expires after 14 days\
    Given an organizer invited me to an event 14 days ago\
    And I have not responded\
    When the invitation expires\
    Then the organizer is told that my invitation expired\
~~~
'
  run python3 "$DELTAS" canonize "$FEATURE" invite-expiry --date 2026-12-01 --deltas "$WORK/reconciled"
  [ "$status" -eq 0 ]
  grep -qx "  Scenario: An unanswered invitation expires after 14 days" "$FEATURE/scenarios/invitation-expiry.feature"
  grep -qx "    Then the organizer is told that my invitation expired" "$FEATURE/scenarios/invitation-expiry.feature"
  refute_grep -q "An expired invitation can't be accepted" "$FEATURE/scenarios/invitation-expiry.feature"
  # The change's file, with the deferred scenario, stays in the archive.
  grep -q "An expired invitation can't be accepted" "$FEATURE/changes/archive/2026-12-01-invite-expiry/scenarios/invitation-expiry.feature"
  rm -rf "$WORK"
}

@test "helper: an added story its deltas don't list is refused" {
  stage_fixture
  printf '%s\n' '---' 'type: story' 'title: "US-009: Extra"' 'description: Extra.' 'status: stable' '---' '' '# US-009: Extra' \
    > "$FEATURE/changes/invite-expiry/stories/US-009-extra.md"
  local before
  before="$(snapshot "$WORK")"
  run python3 "$DELTAS" canonize "$FEATURE" invite-expiry --date 2026-12-01
  [ "$status" -eq 1 ]
  grep -qx "stories/US-009-extra.md: the change holds this file, but its deltas do not list it" <<< "$output"
  [ "$(snapshot "$WORK")" = "$before" ]
  rm -rf "$WORK"
}

@test "helper: a change that revises a feature-root story its deltas don't list is refused" {
  stage_fixture
  cp "$FEATURE/stories/US-001-respond-to-invitation.md" "$FEATURE/changes/invite-expiry/stories/"
  echo "- [ ] An extra criterion" >> "$FEATURE/changes/invite-expiry/stories/US-001-respond-to-invitation.md"
  run python3 "$DELTAS" canonize "$FEATURE" invite-expiry --date 2026-12-01
  [ "$status" -eq 1 ]
  grep -qx "stories/US-001-respond-to-invitation.md: the change holds this file, but its deltas do not list it" <<< "$output"
  [ -d "$FEATURE/changes/invite-expiry" ]
  rm -rf "$WORK"
}

@test "helper: an outer fence longer than any inner fence keeps the whole unit" {
  local work feature
  work="$(mktemp -d)"
  feature="$work/f"
  mkdir -p "$feature/changes/c/deltas"
  printf '%s\n' '---' 'type: feature-spec-facet' 'title: A' 'description: A.' 'status: stable' '---' '' '# A' '' '## Requirements' '' '### FR-01 One' '' 'One.' > "$feature/a.md"
  cat > "$feature/changes/c/deltas/a.delta.md" <<'DELTA'
# Delta: a.md

## ADDED

### FR-02

Section: Requirements

Text:

~~~~markdown
### FR-02 Invitation email

The invitation email has this subject line:

~~~text
You're invited: <event title>
~~~

The email links to the event.
~~~~
DELTA
  run python3 "$DELTAS" canonize "$feature" c --date 2026-12-01
  [ "$status" -eq 0 ]
  grep -qx "You're invited: <event title>" "$feature/a.md"
  [ "$(grep -cx '~~~text\|~~~' "$feature/a.md")" -eq 2 ]
  grep -qx "The email links to the event." "$feature/a.md"
  rm -rf "$work"
}

@test "helper: text after a payload's closing fence is refused" {
  local work feature before
  work="$(mktemp -d)"
  feature="$work/f"
  mkdir -p "$feature/changes/c/deltas"
  printf '%s\n' '# A' '' '## Requirements' '' '### FR-01 One' '' 'One.' > "$feature/a.md"
  # The outer fence is no longer than the inner one, so the payload ends early.
  cat > "$feature/changes/c/deltas/a.delta.md" <<'DELTA'
# Delta: a.md

## ADDED

### FR-02

Section: Requirements

Text:

~~~markdown
### FR-02 Invitation email

~~~text
You're invited: <event title>
~~~

The email links to the event.
~~~
DELTA
  before="$(snapshot "$work")"
  run python3 "$DELTAS" canonize "$feature" c --date 2026-12-01
  [ "$status" -eq 2 ]
  grep -q "text after the closing fence of ADDED FR-02 'Text'" <<< "$output"
  [ "$(snapshot "$work")" = "$before" ]
  rm -rf "$work"
}

@test "helper: an ambiguous insertion section is refused, and a heading path picks one" {
  local work feature before
  work="$(mktemp -d)"
  feature="$work/f"
  mkdir -p "$feature/changes/c/deltas"
  printf '%s\n' '# Roles' '' '## Members' '' '### Requirements' '' '#### MEM-01 Join' '' 'A member joins.' '' \
    '## Guests' '' '### Requirements' '' '#### MEM-02 Visit' '' 'A guest visits.' '' '## Glossary' '' 'Terms.' > "$feature/roles.md"
  printf '%s\n' '# Delta: roles.md' '' '## ADDED' '' '### MEM-03' '' 'Section: Requirements' '' 'Text:' '' '~~~markdown' '#### MEM-03 Leave' '' 'A guest leaves.' '~~~' \
    > "$feature/changes/c/deltas/roles.delta.md"
  before="$(snapshot "$work")"
  run python3 "$DELTAS" canonize "$feature" c --date 2026-12-01
  [ "$status" -eq 1 ]
  grep -qx "MEM-03: section 'Requirements' matches 2 headings in roles.md; name it by its heading path, such as 'Members > Requirements'" <<< "$output"
  [ "$(snapshot "$work")" = "$before" ]

  sed -i.bak 's/^Section: Requirements$/Section: Guests > Requirements/' "$feature/changes/c/deltas/roles.delta.md"
  rm "$feature/changes/c/deltas/roles.delta.md.bak"
  run python3 "$DELTAS" canonize "$feature" c --date 2026-12-01
  [ "$status" -eq 0 ]
  # MEM-03 lands in the Guests section, after MEM-02 and before the glossary.
  [ "$(grep -n '^#### MEM-02\|^#### MEM-03\|^## Glossary' "$feature/roles.md" | cut -d' ' -f2 | tr '\n' ' ')" = "MEM-02 MEM-03 Glossary " ]
  rm -rf "$work"
}

@test "helper: headings inside a fenced code example are not sections or unit boundaries" {
  local work feature
  work="$(mktemp -d)"
  feature="$work/f"
  mkdir -p "$feature/changes/c/deltas"
  cat > "$feature/export.md" <<'DOC'
# Export

## Requirements

### FR-01 Export header

An exported calendar file starts with this header:

~~~markdown
## Requirements
# Calendar export
~~~

The events follow the header.

### FR-02 Export format

An export is a Markdown file.
DOC
  cat > "$feature/changes/c/deltas/export.delta.md" <<'DELTA'
# Delta: export.md

## ADDED

### FR-03

Section: Requirements

Text:

~~~markdown
### FR-03 Export name

An export is named for its calendar.
~~~

## MODIFIED

### FR-01

Base text:

~~~~markdown
### FR-01 Export header

An exported calendar file starts with this header:

~~~markdown
## Requirements
# Calendar export
~~~

The events follow the header.
~~~~

New text:

~~~~markdown
### FR-01 Export header

An exported calendar file starts with this header:

~~~markdown
## Requirements
# Calendar export
~~~

The events follow the header, oldest first.
~~~~
DELTA
  run python3 "$DELTAS" base-check "$feature" "$feature/changes/c"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  run python3 "$DELTAS" canonize "$feature" c --date 2026-12-01
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  grep -qx "The events follow the header, oldest first." "$feature/export.md"
  [ "$(grep -cx '## Requirements' "$feature/export.md")" -eq 2 ]
  # FR-03 joins the real Requirements section, after FR-02.
  [ "$(grep -o '^### FR-0[0-9]' "$feature/export.md" | tr '\n' ' ')" = "### FR-01 ### FR-02 ### FR-03 " ]
  rm -rf "$work"
}

# --- The skill uses the change model ---

@test "skill links the feature bundle and change references and summarizes the model" {
  grep -q "references/feature-bundles.md" "$SCRIPT_DIR/SKILL.md"
  grep -q "references/changes-and-deltas.md" "$SCRIPT_DIR/SKILL.md"
  grep -q "^## Feature Bundles and Changes" "$SCRIPT_DIR/SKILL.md"
  grep -q "^| Ship Signal and Canonization |" "$SCRIPT_DIR/SKILL.md"
  grep -qF '](references/canonization.md)' "$SCRIPT_DIR/SKILL.md"
}

@test "lifecycle map ends with the ship signal and canonization" {
  local route promotion ship release modernization
  route=$(sed -n '/^## Route$/,/^## Implementation Boundary$/p' "$SCRIPT_DIR/SKILL.md")
  promotion=$(grep '^| Promotion |' <<< "$route")
  grep -q "overlap check" <<< "$promotion"
  grep -qF 'the promotion PR, which moves the change to `features/{feature}/changes/{change}/`' <<< "$promotion"
  grep -q "^| Ship Signal and Canonization | Ship signal fired" <<< "$route"
  grep -q "^| Ship Signal and Canonization | .*base check" <<< "$route"
  # The lifecycle rows end with it: after the Release Check, before the adoption workflows.
  release=$(grep -n "^| Release Check |" <<< "$route" | cut -d: -f1)
  ship=$(grep -n "^| Ship Signal and Canonization |" <<< "$route" | cut -d: -f1)
  modernization=$(grep -n "^| Modernization |" <<< "$route" | cut -d: -f1)
  [ -n "$release" ] && [ -n "$ship" ] && [ -n "$modernization" ]
  [ "$ship" -eq $((release + 1)) ]
  [ "$modernization" -eq $((ship + 1)) ]
}

@test "discovery classifies the work and never creates a competing feature directory" {
  local text
  text=$(joined "$SCRIPT_DIR/SKILL.md")
  grep -q "Classify the work as a new feature, an incremental amendment, an evolution or migration, or a fundamental change" <<< "$text"
  grep -q "never a competing feature directory" <<< "$text"
  grep -q 'x-amends: {feature}' <<< "$text"
}

@test "the story and scenario routes name ADDED and MODIFIED, with app-local scenarios accounted separately" {
  local stories scenarios
  stories=$(grep '^| User Stories |' "$SCRIPT_DIR/SKILL.md")
  scenarios=$(grep '^| BDD Scenarios |' "$SCRIPT_DIR/SKILL.md")
  [ -n "$stories" ] && [ -n "$scenarios" ]
  for row in "$stories" "$scenarios"; do
    grep -q 'adds or revises has its own whole-file delta entry' <<< "$row"
    grep -qF '`ADDED` for a file new to the feature root, `MODIFIED` for a revised one' <<< "$row"
    # Not only revised files: an added file needs its entry too.
    refute_grep -q 'each revised [a-z]* *file listed' <<< "$row"
  done
  grep -qF 'accounted for separately, in the delta'"'"'s `## App-local scenario files` section' <<< "$scenarios"
  # The workflow references state the same contract as changes-and-deltas.md.
  local contract
  contract=$(joined "$SCRIPT_DIR/references/changes-and-deltas.md")
  grep -qF '`ADDED` for a file new to the feature root, `MODIFIED` for a revised one' <<< "$contract"
  for ref in user-stories bdd-scenarios; do
    grep -qF '`ADDED` for a file new to the feature root, `MODIFIED` for a revised one' <<< "$(joined "$SCRIPT_DIR/references/$ref.md")" \
      || { echo "$ref.md does not name ADDED and MODIFIED" >&2; return 1; }
  done
  grep -qF 'The change accounts for app-local scenario files separately' <<< "$(joined "$SCRIPT_DIR/references/bdd-scenarios.md")"
}

@test "requirements produce the change's PRD, TRD and deltas" {
  grep -q 'docs/product/shaping/{feature}--{change}/deltas/{facet}.delta.md' "$SCRIPT_DIR/SKILL.md"
  grep -q "^## Deltas" "$SCRIPT_DIR/references/requirements.md"
  grep -q "Every PRD and TRD describes a change, including a feature's first version" "$SCRIPT_DIR/references/requirements.md"
}

@test "no workflow file still uses the one-directory-per-feature shaping layout" {
  for file in SKILL.md docs/METHODOLOGY.md references/requirements.md references/user-stories.md \
      references/bdd-scenarios.md templates/AGENTS.md.tmpl templates/README.md.tmpl \
      templates/shaping/AGENTS.md.tmpl templates/features/AGENTS.md.tmpl; do
    refute_grep -q 'shaping/{feature}/' "$SCRIPT_DIR/$file"
  done
  refute_grep -q 'shaping/{feature}/' "$REPO_ROOT/plugins/product-development/README.md"
}

@test "PRDs and TRDs carry no changelog; the feature log records history" {
  refute_grep -q "^## Changelog" "$SCRIPT_DIR/references/requirements.md"
  refute_grep -q "Every PRD and TRD ends with a changelog" "$SCRIPT_DIR/references/requirements.md"
  refute_grep -q "^## Changelog" "$SCRIPT_DIR/docs/METHODOLOGY.md"
  refute_grep -q "Living document with changelog" "$SCRIPT_DIR/docs/METHODOLOGY.md" "$SCRIPT_DIR/SKILL.md"
  grep -q "^## Feature Log Conventions" "$SCRIPT_DIR/docs/METHODOLOGY.md"
  grep -q "PRDs and TRDs have no changelog section" "$SCRIPT_DIR/references/requirements.md"
  refute_grep -q "PRDs and TRDs keep a changelog" "$REPO_ROOT/plugins/product-development/README.md"
}

@test "change records may use planning tense; TRD Dependencies and Files are change-scoped plans" {
  local req="$SCRIPT_DIR/references/requirements.md"
  grep -q "^## Tense" "$req"
  grep -q "planning tense is correct in them" "$req"
  grep -q "They are not re-tensed after the change ships" "$req"
  grep -qE '^5\. \*\*Dependencies\*\* \(change-scoped plan\)' "$req"
  grep -qE '^6\. \*\*Files\*\* \(change-scoped plan\)' "$req"
  grep -q "Dependencies and Files are change-scoped plans" "$req"
  grep -q "The feature spec holds no file lists and no add-and-remove dependency tables" "$req"
}

@test "methodology defines the change model, both checks, both logs and the classifications" {
  local m="$SCRIPT_DIR/docs/METHODOLOGY.md"
  grep -q "^## The Change Model" "$m"
  for term in "feature spec" "change" "spec unit" "Canonization" "feature log" "lineage log" "overlap check" "base check"; do
    grep -q "\*\*$term\*\*" "$m" || { echo "methodology misses $term" >&2; return 1; }
  done
  grep -q "^## Classifying a Change" "$m"
  grep -q "ADR 0002" "$m"
  grep -q "ADR 0003" "$m"
}

@test "stories follow their change instead of carrying a status field" {
  local us="$SCRIPT_DIR/references/user-stories.md"
  refute_grep -q '^\*\*Status:\*\*' "$us"
  grep -q "A story has no status field of its own" "$us"
  grep -q '^type: story$' "$us"
}

@test "scaffolded docs describe feature bundles, changes and canonization" {
  local work
  work="$(mktemp -d)"
  run "$SCRIPT_DIR/scripts/init.sh" "$work" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  grep -q 'changes/{change}/' "$work/docs/product/README.md"
  grep -q 'features/log.md' "$work/docs/product/README.md"
  grep -q '^Canonization' "$work/docs/product/README.md"
  grep -q 'Every PRD and TRD describes a change' "$work/docs/product/AGENTS.md"
  grep -q 'Run the overlap check' "$work/docs/product/AGENTS.md"
  grep -q 'canonize the change' "$work/docs/product/AGENTS.md"
  grep -q '{feature}--{change}/' "$work/docs/product/shaping/AGENTS.md"
  grep -q 'changes/{change}/' "$work/docs/product/features/AGENTS.md"
  grep -q 'not left as a stub' "$work/docs/product/features/AGENTS.md"
  rm -rf "$work"
}
