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
  for entry in 'log.md' '<feature-id>-spec.md' '<facet>.md' 'changes/<change>/' \
      'deltas/<facet>.delta.md' 'changes/archive/YYYY-MM-DD-<change>/' 'stories/' 'scenarios/\*.feature'; do
    grep -q "^ *$entry" "$ref" || { echo "layout misses $entry" >&2; return 1; }
  done
  grep -q "The feature root holds shipped behavior only" "$ref"
  grep -q 'okf_version: "0.3"' "$ref"
}

@test "feature bundle reference maps OKF status from the path" {
  local ref="$SCRIPT_DIR/references/feature-bundles.md"
  grep -qE '^\| `ideas/`, `shaping/` \| `draft` \|$' "$ref"
  grep -qE '^\| `features/<feature-id>/changes/<change>/` .*\| `stable` \|$' "$ref"
  grep -qE '^\| Feature spec, .*\| `stable` \|$' "$ref"
  grep -qE '^\| `features/<feature-id>/changes/archive/` \| `deprecated` \|$' "$ref"
}

@test "spec units are headings that start with a stable ID, and scenario files are whole-file units" {
  local text
  text=$(joined "$SCRIPT_DIR/references/feature-bundles.md")
  grep -q "A unit is a heading whose text starts with the unit's ID" <<< "$text"
  grep -q "IDs are unique within the feature and never reused" <<< "$text"
  grep -q "A scenario file at the feature root is a spec unit as a whole file" <<< "$text"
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

@test "lineage log records splits, merges, drops, dropped changes and closed promotion PRs without stubs" {
  local ref="$SCRIPT_DIR/references/feature-bundles.md"
  grep -q '`docs/product/features/log.md` is the lineage log' "$ref"
  for event in "Feature split" "Feature merge" "Feature drop" "Dropped change" "Promotion PR closed without merging"; do
    grep -q "\*\*$event\*\*" "$ref" || { echo "lineage log misses $event" >&2; return 1; }
  done
  grep -q "### No stub bundles" "$ref"
  grep -q "links the last commit that had it" "$ref"
  grep -q "### Worked example: a merge" "$ref"
  grep -q "No \`calendar-links\` directory remains" "$ref"
}

# --- Changes and deltas ---

@test "every PRD and TRD describes a change, including the first version" {
  local text
  text=$(joined "$SCRIPT_DIR/references/changes-and-deltas.md")
  grep -q "including the feature's first version. Every PRD and TRD describes a change" <<< "$text"
  grep -q "Planning tense is correct in its PRD and TRD" <<< "$text"
  grep -q "delta text .* durable tense" <<< "$(tr 'A-Z' 'a-z' <<< "$text")"
}

@test "the four classifications each map to a path" {
  local ref="$SCRIPT_DIR/references/changes-and-deltas.md"
  for class in "Independent new feature" "Incremental amendment" "Evolution or migration" "Fundamental change"; do
    grep -qE "^\| $class \|" "$ref" || { echo "missing classification $class" >&2; return 1; }
  done
  grep -q 'x-amends: <feature-id>' "$ref"
}

@test "change states come from the path and two signals, with the OKF status mapping" {
  local ref="$SCRIPT_DIR/references/changes-and-deltas.md"
  grep -qE '^\| Idea \| `ideas/` \| — \| `draft` \|$' "$ref"
  grep -qE '^\| Shaping \| `shaping/<feature-id>--<change>/` \| — \| `draft` \|$' "$ref"
  grep -qE '^\| In review \| `shaping/<feature-id>--<change>/` \| Its promotion PR is open \| `draft` \|$' "$ref"
  grep -qE '^\| Ratified \| `features/<feature-id>/changes/<change>/` \| Its promotion PR merged \| `stable` \|$' "$ref"
  grep -qE '^\| Shipped \| `features/<feature-id>/changes/<change>/` \| A feature-log entry records the ship signal \| `stable` \|$' "$ref"
  grep -qE '^\| Canonized \| `features/<feature-id>/changes/archive/YYYY-MM-DD-<change>/` \| — \| `deprecated` \|$' "$ref"
  grep -qE '^\| Dropped \| Deleted \| A lineage-log entry records the drop and its reason \| — \|$' "$ref"
}

@test "a shaping directory holds one change and is named for its feature and change" {
  local text
  text=$(joined "$SCRIPT_DIR/references/changes-and-deltas.md")
  grep -q 'While shaped, a change lives in `shaping/<feature-id>--<change>/`, one directory per change' <<< "$text"
  grep -q "A change name is unique within its feature, including the change archive" <<< "$text"
}

@test "deltas list added, modified and removed units, and modified and removed units record base text" {
  local ref="$SCRIPT_DIR/references/changes-and-deltas.md"
  grep -qE '^\| `ADDED` \|' "$ref"
  grep -qE '^\| `MODIFIED` \| `Base text:` .* `New text:`' "$ref"
  grep -qE '^\| `REMOVED` \| `Base text:`' "$ref"
  grep -q "Copy base text from the current feature spec" "$ref"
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
}

@test "canonization is summarized and its workflow reference is left to issue #21" {
  local text
  text=$(joined "$SCRIPT_DIR/references/changes-and-deltas.md")
  grep -q "## Shipping and canonization" "$SCRIPT_DIR/references/changes-and-deltas.md"
  grep -q "#21 (canonize shipped changes into the feature spec)" <<< "$text"
  grep -q "The archive keeps the ratified deltas unchanged" <<< "$text"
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

@test "feature spec templates contain no planning-tense prompts" {
  for tmpl in feature-spec-overview feature-spec-facet; do
    local file="$SCRIPT_DIR/templates/documents/$tmpl.md.tmpl"
    refute_grep -qiE '\bwill\b|to be (created|built|added)|\bplanned\b|\bproposed\b|add and remove|\b(Create|Modify|Remove)\b|\bDependencies\b|\bif .* is approved\b|changelog' "$file"
  done
}
