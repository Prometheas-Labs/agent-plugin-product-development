#!/usr/bin/env bats

# Tests for tools/lint-docs.py: one clean tree, one broken example per rule.

PLUGIN_ROOT="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
LINT="$PLUGIN_ROOT/tools/lint-docs.py"

# A minimal skill that breaks no rule.
setup() {
  ROOT="$BATS_TEST_TMPDIR/repo"
  SKILL="$ROOT/plugins/product-development/skills/product-development"
  mkdir -p "$SKILL/references" "$SKILL/templates/documents"
  printf '%s\n' '---' 'name: product-development' 'description: Shape features.' '---' '' '# Skill' '' \
    'See [first](references/first.md).' > "$SKILL/SKILL.md"
  printf '%s\n' '# First' '' '## A `code` heading' '' 'See [second](second.md#only-section) and [above](#a-code-heading).' \
    > "$SKILL/references/first.md"
  printf '%s\n' '# Second' '' '## Only section' '' '```markdown' '[example](missing.md)' '```' \
    > "$SKILL/references/second.md"
  printf '%s\n' '---' 'type: vision' 'title: Vision' 'description: A vision.' 'status: stable' '---' \
    > "$SKILL/templates/documents/vision.md.tmpl"
}

# Runs the linter and expects exactly one finding, starting with $1.
expect_finding() {
  run python3 "$LINT" "$ROOT"
  [ "$status" -eq 1 ] || { echo "status $status: $output" >&2; return 1; }
  [ "${#lines[@]}" -eq 1 ] || { echo "$output" >&2; return 1; }
  [[ "$output" == "plugins/product-development/skills/product-development/$1"* ]] || { echo "$output" >&2; return 1; }
}

@test "a clean tree passes, and so do this repository's docs" {
  run python3 "$LINT" "$ROOT"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  run python3 "$LINT"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
}

@test "a link to a missing file fails" {
  echo 'See [gone](gone.md).' >> "$SKILL/references/second.md"
  expect_finding "references/second.md:8: link gone.md"
}

@test "a link to a missing file in angle brackets fails, and a placeholder link passes" {
  echo 'See [gone](<gone.md>) and [one](<link>).' >> "$SKILL/references/second.md"
  expect_finding "references/second.md:8: link gone.md"
}

@test "a link with a fragment to a directory or a file that is not Markdown passes" {
  printf '\377\000' > "$SKILL/references/flow.png"
  mkdir "$SKILL/references/dir.md"
  echo 'See [the flow](flow.png#xywh=0,0,9,9) and [a directory](dir.md#part).' >> "$SKILL/references/second.md"
  run python3 "$LINT" "$ROOT"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
}

@test "a link to a renamed heading fails" {
  sed -i.bak 's/^## Only section$/## Renamed section/' "$SKILL/references/second.md"
  expect_finding "references/first.md:5: link second.md#only-section"
}

@test "a reference that SKILL.md does not reach fails" {
  echo '# Orphan' > "$SKILL/references/orphan.md"
  expect_finding "references/orphan.md:1:"
}

@test "SKILL.md over its line or character limit fails" {
  cp "$SKILL/SKILL.md" "$BATS_TEST_TMPDIR/skill"
  printf 'line\n%.0s' {1..113} >> "$SKILL/SKILL.md"
  expect_finding "SKILL.md:1: 121 lines"
  { cat "$BATS_TEST_TMPDIR/skill"; printf 'x%.0s' {1..20000}; } > "$SKILL/SKILL.md"
  expect_finding "SKILL.md:1: 20"
}

@test "SKILL.md front matter that is missing a key or is not valid YAML fails" {
  sed -i.bak 's/^description: .*/description: Use it for: features./' "$SKILL/SKILL.md"
  expect_finding "SKILL.md:1: front matter is not valid YAML"
  sed -i.bak '/^description: /d' "$SKILL/SKILL.md"
  expect_finding "SKILL.md:1: front matter description is missing"
}

@test "a document template that fails the profile check's own rules fails" {
  local template="$SKILL/templates/documents/vision.md.tmpl"
  # Quoting a value changes nothing; a number is not a title.
  sed -i.bak 's/^status: stable$/status: "stable"/' "$template"
  run python3 "$LINT" "$ROOT"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  sed -i.bak 's/^title: .*/title: 42/' "$template"
  expect_finding "templates/documents/vision.md.tmpl:1: title is not a string"
  sed -i.bak 's/^title: .*/title: Vision/; s/^status: .*/status: draft/' "$template"
  expect_finding "templates/documents/vision.md.tmpl:1: status 'draft'"
  sed -i.bak 's/^type: .*/type: prd/; s/^status: .*/status: stable/' "$template"
  expect_finding "templates/documents/vision.md.tmpl:1: type is not 'vision'"
  echo '# Vision' > "$template"
  expect_finding "templates/documents/vision.md.tmpl:1: no type"
  # The profile accepts a CONTEXT.md without a type, so the linter reports it.
  rm "$template"
  echo '# Context' > "$SKILL/templates/documents/CONTEXT.md.tmpl"
  expect_finding "templates/documents/CONTEXT.md.tmpl:1: type is not 'CONTEXT'"
}

@test "an open-questions table with other columns fails, in a code block too" {
  printf '%s\n' '```markdown' '| ID | Question | Owner |' '|----|----------|-------|' '```' >> "$SKILL/references/second.md"
  expect_finding "references/second.md:9: open-questions columns"
}

@test "a command that runs a shipped script by a bare path fails" {
  echo 'Run `python3 scripts/okf-profile.py check docs/product`.' >> "$SKILL/references/second.md"
  expect_finding "references/second.md:8:"
  sed -i.bak 's|python3 scripts/okf-profile.py|./scripts/okf-profile.py|' "$SKILL/references/second.md"
  expect_finding "references/second.md:8:"
  printf 'Run `./scripts/okf-profile.py\tcheck`.\n' >> "$SKILL/references/second.md"
  run python3 "$LINT" "$ROOT"
  [ "${#lines[@]}" -eq 2 ] || { echo "$output" >&2; return 1; }
  sed -i.bak '9d' "$SKILL/references/second.md"
  # Naming the file is not running it.
  echo 'The check is in `./scripts/okf-profile.py`.' >> "$SKILL/references/second.md"
  expect_finding "references/second.md:8:"
  sed -i.bak '8s|./scripts/okf-profile.py|python3 "<skill-dir>/scripts/okf-profile.py"|' "$SKILL/references/second.md"
  run python3 "$LINT" "$ROOT"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
}
