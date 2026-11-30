#!/usr/bin/env bats

# Tests for the OKF v0.3 profile of docs/product/: the profile reference,
# scripts/okf-profile.py (index generator and profile checks), the profile
# fixture, and the fixture against the pinned upstream validator.

SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../../.." && pwd)"
PROFILE="$SCRIPT_DIR/scripts/okf-profile.py"
REF="$SCRIPT_DIR/references/okf-profile.md"
FIXTURE="$SCRIPT_DIR/tests/fixtures/okf-profile"
VALIDATOR="$SCRIPT_DIR/tests/vendor/okf/validate.py"
FRONT_MATTER_EXAMPLES="$SCRIPT_DIR/tests/helpers/front_matter_examples.py"
PIN="527e81aff55992be21507e97004286789126f88c"
PIN_SHA256="7f92df7d6a2118a5b7e5c388aa97de48f6ad31b942abc9e2fc7d344830661f49"
LICENSE_SHA256="8c6db340475136df3c1201d458fa5755698eace76e510471ecc9d857d6083dac"

setup() {
  WORK="$(mktemp -d)"
  BUNDLE="$WORK/product"
  cp -R "$FIXTURE" "$BUNDLE"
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

# Runs the upstream validator; sets $status and $output.
upstream() {
  run python3 "$VALIDATOR" "$1"
}

# Replaces the front matter value of KEY in FILE.
set_key() {
  local file="$1" key="$2" value="$3"
  python3 - "$file" "$key" "$value" <<'EOF'
import re, sys
path, key, value = sys.argv[1:]
text = open(path).read()
new, n = re.subn(rf"(?m)^{re.escape(key)}:.*$", f"{key}: {value}", text, count=1)
if n == 0:
    new = text.replace("---\n", f"---\n{key}: {value}\n", 1)
open(path, "w").write(new)
EOF
}

# Removes the front matter line for KEY in FILE.
drop_key() {
  sed -i.bak "/^$2:/d" "$1" && rm -f "$1.bak"
}

# --- Reference ---

@test "every script invocation in SKILL.md, the references, the templates and init.sh's output uses the installed skill's path" {
  local bare out
  local -a docs
  # A command line names the script, then a subcommand, path or flag. The
  # scripts stay in the installed skill; init.sh copies none of them. The
  # templates are scaffolded into projects, so they follow the same rule.
  docs=("$SCRIPT_DIR/SKILL.md" "$SCRIPT_DIR"/references/*.md)
  while IFS= read -r file; do docs+=("$file"); done < <(find "$SCRIPT_DIR/templates" -type f -name '*.tmpl')
  bare=$(grep -nE '(^|[^>/[:alnum:]_-])(\./)?scripts/(open-questions|okf-profile|feature-tags)\.py"? [a-z./-]|(^|[^>/[:alnum:]_-])(\./)?scripts/init\.sh"? [a-z./-]' \
    "${docs[@]}" || true)
  [ -z "$bare" ] || { echo "$bare" >&2; return 1; }
  # A script named with no path at all, then a subcommand, is bare too.
  bare=$(grep -nE '(^|[^/[:alnum:]_-])(open-questions|okf-profile|feature-tags)\.py"? (index|check|blocking)' \
    "${docs[@]}" || true)
  [ -z "$bare" ] || { echo "$bare" >&2; return 1; }
  # init.sh prints its next steps with the scripts' installed path.
  mkdir -p "$WORK/project"
  out=$("$SCRIPT_DIR/scripts/init.sh" "$WORK/project" --non-interactive --project-name "X")
  bare=$(grep -E '(open-questions|okf-profile|feature-tags)\.py' <<< "$out" | grep -vF "\"$SCRIPT_DIR/scripts/" || true)
  [ -z "$bare" ] || { echo "$bare" >&2; return 1; }
  grep -qF 'python3 "<skill-dir>/scripts/open-questions.py" index docs/product' "$SCRIPT_DIR/templates/open-questions.md.tmpl"
  grep -qF 'python3 "<skill-dir>/scripts/open-questions.py" check docs/product' "$SCRIPT_DIR/SKILL.md"
  grep -qF '`scripts/init.sh` does not copy them into the project' "$SCRIPT_DIR/SKILL.md"
}

@test "profile reference names the closed type list and links the status tables it reuses" {
  [ -f "$REF" ]
  local type
  for type in constitution vision research-note idea shaping feature-spec-overview \
      feature-spec-facet prd trd delta story delivery-plan open-questions; do
    grep -q "| \`$type\` |" "$REF" || { echo "type $type missing from the type table" >&2; return 1; }
  done
  grep -q '(feature-bundles.md#the-product-bundle)' "$REF"
  grep -q '(changes-and-deltas.md#change-states)' "$REF"
  grep -q 'okf_version: "0.3"' "$REF"
  grep -q "type \`vision\` with the tag \`companion\`" <<< "$(joined "$REF")"
}

@test "profile reference keeps profile checks separate from OKF conformance and pins the validator" {
  local text
  text=$(joined "$REF")
  grep -q "A bundle can pass the upstream validator and still fail the profile" <<< "$text"
  grep -q "blob/$PIN/skills/okf-generate/scripts/validate.py" "$REF"
  grep -qF 'python3 "<skill-dir>/scripts/okf-profile.py" index docs/product' "$REF"
  grep -qF 'python3 "<skill-dir>/scripts/okf-profile.py" check docs/product' "$REF"
  grep -q "Direct agent navigation" "$REF"
  grep -q "Rollback" "$REF"
}

@test "skill and feature-bundles reference link the profile reference" {
  grep -q 'references/okf-profile.md' "$SCRIPT_DIR/SKILL.md"
  grep -q '(okf-profile.md)' "$SCRIPT_DIR/references/feature-bundles.md"
  grep -q 'okf-profile.bats' "$REPO_ROOT/docs/development.md"
}

@test "commands resolve the script from the installed skill and the bundle from the project root" {
  local file
  for file in "$REF" "$SCRIPT_DIR/SKILL.md"; do
    grep -qF '"<skill-dir>/scripts/okf-profile.py" index docs/product' "$file" \
      || { echo "$file: no skill-dir command" >&2; return 1; }
    # A bare scripts/ path resolves against the project, where the script is not.
    refute_grep -qE '(python3 |`)scripts/okf-profile\.py (index|check)' "$file"
  done
  grep -q '`<skill-dir>` is the directory that holds this skill' <<< "$(joined "$REF")"
}

@test "foundation document examples open with OKF front matter and give status by path" {
  local ref example
  for ref in product-constitution product-vision; do
    # Every fenced example that shows the metadata block opens with front matter.
    example=$(awk '/^```md$/{f=1; buf=""; next} f && /^```$/{f=0; if (buf ~ /Version: /) print buf; next} f{buf=buf $0 "\n"}' \
      "$SCRIPT_DIR/references/$ref.md")
    [ -n "$example" ] || { echo "$ref: no metadata example" >&2; return 1; }
    [ "$(head -1 <<< "$example")" = "---" ] || { echo "$ref: example opens with $(head -1 <<< "$example")" >&2; return 1; }
    grep -qx 'status: stable' <<< "$example"
    python3 "$FRONT_MATTER_EXAMPLES" "$SCRIPT_DIR" - "$ref metadata example" <<< "$example"
    grep -q 'deprecated' <<< "$(joined "$SCRIPT_DIR/references/$ref.md")"
  done
  # The Sync Impact Report sits below the front matter, never above it.
  example=$(awk '/^```md$/{f=1; buf=""; next} f && /^```$/{f=0; if (buf ~ /Sync Impact Report/) print buf; next} f{buf=buf $0 "\n"}' \
    "$SCRIPT_DIR/references/product-constitution.md")
  [ "$(head -1 <<< "$example")" = "---" ]
  [ "$(grep -n '^<!--$' <<< "$example" | cut -d: -f1)" -gt "$(grep -n '^---$' <<< "$example" | sed -n 2p | cut -d: -f1)" ]
  python3 "$FRONT_MATTER_EXAMPLES" "$SCRIPT_DIR" - "constitution amendment example" <<< "$example"
}

@test "every front matter example in references and templates parses with the profile's YAML loader" {
  run python3 "$FRONT_MATTER_EXAMPLES" "$SCRIPT_DIR"
  echo "$output"
  [ "$status" -eq 0 ]
  # The scan finds the examples: the foundation documents and the templates.
  [[ "${lines[-1]}" == *" front matter examples, 0 invalid" ]]
  [ "${lines[-1]%% *}" -ge 10 ]
}

# --- Vendored upstream validator ---

@test "vendored validator is the upstream file at the pinned commit" {
  [ "$(shasum -a 256 "$VALIDATOR" | cut -d' ' -f1)" = "$PIN_SHA256" ]
  grep -q "$PIN" "$SCRIPT_DIR/tests/vendor/okf/README.md"
  grep -q "$PIN_SHA256" "$SCRIPT_DIR/tests/vendor/okf/README.md"
  grep -q "Apache License" "$SCRIPT_DIR/tests/vendor/okf/LICENSE.md"
}

@test "vendored licence is the upstream LICENSE.md at the pinned commit, byte for byte" {
  [ "$(shasum -a 256 "$SCRIPT_DIR/tests/vendor/okf/LICENSE.md" | cut -d' ' -f1)" = "$LICENSE_SHA256" ]
  grep -q "$LICENSE_SHA256" "$SCRIPT_DIR/tests/vendor/okf/README.md"
  # Vendored files keep upstream whitespace; git diff --check skips them.
  git -C "$REPO_ROOT" check-attr whitespace -- \
    plugins/product-development/skills/product-development/tests/vendor/okf/LICENSE.md | grep -q ': whitespace: unset$'
}

# --- The fixture and both consumers ---

@test "only the two upstream files skip whitespace checks" {
  local vendor="plugins/product-development/skills/product-development/tests/vendor/okf" file
  for file in LICENSE.md validate.py; do
    [ "$(git -C "$REPO_ROOT" check-attr whitespace -- "$vendor/$file")" = "$vendor/$file: whitespace: unset" ]
  done
  [ "$(git -C "$REPO_ROOT" check-attr whitespace -- "$vendor/README.md")" = "$vendor/README.md: whitespace: unspecified" ]
}

@test "fixture passes the profile checks" {
  run python3 "$PROFILE" check "$FIXTURE"
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"profile checks passed"* ]]
}

@test "fixture conforms to OKF v0.3 under the pinned upstream validator" {
  upstream "$FIXTURE"
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"0 errors"* ]]
  [[ "$output" == *"The bundle is conformant."* ]]
}

@test "every skill fixture conforms to OKF v0.3, feature and lineage logs included" {
  local dir
  for dir in "$SCRIPT_DIR"/tests/fixtures/*/; do
    upstream "$dir"
    [ "$status" -eq 0 ] || { echo "$dir: $output" >&2; return 1; }
  done
}

@test "fixture covers type and status for foundation documents, research, delivery plan, register and companions" {
  # file|type|status
  local row file type status
  for row in \
      "constitution.md|constitution|stable" \
      "vision.md|vision|stable" \
      "vision-experience.md|vision|stable" \
      "constitutions/constitution-v1.0.0.md|constitution|deprecated" \
      "visions/vision-v1.0.0.md|vision|deprecated" \
      "research/market-context.md|research-note|stable" \
      "roadmap.md|delivery-plan|stable" \
      "open-questions.md|open-questions|stable" \
      "ideas/offline-calendars.md|idea|draft" \
      "shaping/shared-calendars--decline-with-note/decline-with-note.md|shaping|draft" \
      "features/shared-calendars/shared-calendars-spec.md|feature-spec-overview|stable" \
      "features/shared-calendars/invitations.md|feature-spec-facet|stable" \
      "features/shared-calendars/changes/invite-expiry/PRD.md|prd|stable" \
      "features/shared-calendars/changes/archive/2026-09-14-event-invitations/PRD.md|prd|deprecated"; do
    IFS='|' read -r file type status <<< "$row"
    grep -qx "type: $type" "$FIXTURE/$file" || { echo "$file: type $type" >&2; return 1; }
    grep -qx "status: $status" "$FIXTURE/$file" || { echo "$file: status $status" >&2; return 1; }
  done
  grep -qx -- "- companion" "$FIXTURE/vision-experience.md"
  # Files that are not concepts keep their roles without front matter.
  for file in README.md AGENTS.md CONTEXT.md; do
    [ "$(head -1 "$FIXTURE/$file")" != "---" ]
  done
  ls "$FIXTURE"/features/shared-calendars/scenarios/*.feature >/dev/null
}

@test "fixture deltas follow the change and delta contract" {
  local deltas="$SCRIPT_DIR/tests/helpers/deltas.py"
  local feature="$BUNDLE/features/shared-calendars"
  local archived="$feature/changes/archive/2026-09-14-event-invitations"

  # The archived change: its delta lists every unit and file the feature log
  # says canonization added, and those files sit at the feature root.
  run python3 -B - "$SCRIPT_DIR/tests/helpers" "$archived/deltas/invitations.delta.md" "$feature" <<'EOF'
import sys
from pathlib import Path
sys.path.insert(0, sys.argv[1])
import deltas
entries = deltas.parse_delta(Path(sys.argv[2]))
added = sorted(e["unit"] for e in entries if e["section"] == "ADDED")
want = ["FR-03", "FR-04", "scenarios/invitation-responses.feature", "stories/US-001-respond-to-invitation.md"]
assert added == want, added
assert [e["unit"] for e in entries if e["section"] == "DOCUMENT"] == ["DOCUMENT"]
for unit in want[2:]:
    assert (Path(sys.argv[3]) / unit).is_file(), unit
EOF
  echo "$output"
  [ "$status" -eq 0 ]

  # Before that change the feature held none of what it added: the delta's
  # base check passes against the bundle without them.
  local before="$WORK/before/shared-calendars"
  mkdir -p "$before" && cp "$feature/shared-calendars-spec.md" "$feature/log.md" "$before/"
  run python3 "$deltas" base-check "$before" "$archived"
  echo "$output"
  [ "$status" -eq 0 ]

  # The ratified change and the shaped change touch different units and
  # both canonize, the shaped one once its promotion PR moves it.
  run python3 "$deltas" overlap "$feature/changes/invite-expiry" "$BUNDLE/shaping/shared-calendars--decline-with-note"
  echo "$output"
  [ "$status" -eq 0 ]
  run python3 "$deltas" canonize "$feature" invite-expiry --date 2026-12-01
  echo "$output"
  [ "$status" -eq 0 ]
  mv "$BUNDLE/shaping/shared-calendars--decline-with-note" "$feature/changes/decline-with-note"
  run python3 "$deltas" canonize "$feature" decline-with-note --date 2026-12-15
  echo "$output"
  [ "$status" -eq 0 ]
  [ -f "$feature/stories/US-002-decline-with-note.md" ]
  [ -f "$feature/scenarios/decline-with-note.feature" ]
  grep -qx '### FR-13 Decline note' "$feature/invitations.md"
}

# --- Index generator ---

@test "fixture indexes are fresh, and regenerating them changes nothing" {
  run python3 "$PROFILE" index --check "$FIXTURE"
  echo "$output"
  [ "$status" -eq 0 ]
  run python3 "$PROFILE" index "$BUNDLE"
  [ "$status" -eq 0 ]
  run diff -r "$FIXTURE" "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
}

@test "every fixture directory has an index.md, and only the root one has front matter" {
  local dir
  while IFS= read -r dir; do
    [ -f "$dir/index.md" ] || { echo "$dir has no index.md" >&2; return 1; }
    if [ "$dir" = "$FIXTURE" ]; then
      [ "$(head -1 "$dir/index.md")" = "---" ]
    else
      [ "$(head -1 "$dir/index.md")" != "---" ] || { echo "$dir/index.md has front matter" >&2; return 1; }
    fi
  done < <(find "$FIXTURE" -type d)
}

@test "regeneration keeps the bundle-root front matter byte for byte and replaces the body" {
  sed -n '1p' "$BUNDLE/index.md" | grep -qx -- '---'
  grep -q '^license: CC-BY-4.0$' "$BUNDLE/index.md"
  grep -q '^x-maintainer: ' "$BUNDLE/index.md"
  printf '%s\n' "Hand-written text that regeneration replaces." >> "$BUNDLE/index.md"
  run python3 "$PROFILE" index "$BUNDLE"
  [ "$status" -eq 0 ]
  refute_grep -q "Hand-written text" "$BUNDLE/index.md"
  cmp "$FIXTURE/index.md" "$BUNDLE/index.md"
}

@test "regeneration keeps CRLF and byte-order-marked root front matter byte for byte" {
  local bom prefix
  for bom in '' $'\xef\xbb\xbf'; do
    rm -rf "$BUNDLE" && cp -R "$FIXTURE" "$BUNDLE"
    prefix="${bom}"$'---\r\nokf_version: "0.3"\r\ntitle: Product documents\r\n---\r\n'
    printf '%s%s\r\n' "$prefix" 'Old body.' > "$BUNDLE/index.md"
    run python3 "$PROFILE" index "$BUNDLE"
    [ "$status" -eq 0 ]
    [ "$(head -c "$(printf '%s' "$prefix" | wc -c)" "$BUNDLE/index.md" | od -An -tx1)" = "$(printf '%s' "$prefix" | od -An -tx1)" ] \
      || { echo "prefix changed (bom='$bom')" >&2; od -c "$BUNDLE/index.md" | head -5 >&2; return 1; }
    refute_grep -q 'Old body' "$BUNDLE/index.md"
    cp "$BUNDLE/index.md" "$WORK/first.md"
    run python3 "$PROFILE" index --check "$BUNDLE"
    echo "$output"
    [ "$status" -eq 0 ]
    run python3 "$PROFILE" index "$BUNDLE"
    cmp "$WORK/first.md" "$BUNDLE/index.md"
  done
}

@test "index writes a bundle-root index.md declaring okf_version 0.3 when there is none" {
  rm "$BUNDLE/index.md"
  run python3 "$PROFILE" index "$BUNDLE"
  [ "$status" -eq 0 ]
  [ "$(sed -n 1,3p "$BUNDLE/index.md")" = "$(printf '%s\n' '---' 'okf_version: "0.3"' '---')" ]
}

@test "a directory index lists documents with title and description, directories, and other files" {
  local index="$FIXTURE/features/shared-calendars/index.md"
  grep -qx '# Documents' "$index"
  grep -qx '\* \[Invitations\](invitations.md) - How people are invited to a shared calendar and how they respond.' "$index"
  grep -qx '# Directories' "$index"
  grep -qx '\* \[changes/\](changes/) - Ratified changes waiting to ship or to be canonized.' "$index"
  grep -qx '# Other files' "$index"
  grep -qx '\* \[log.md\](log.md) - Feature log: dated history and the reasons behind each change.' "$index"
  # A directory takes its description from its lead document.
  grep -qx '\* \[shared-calendars/\](shared-calendars/) - Calendars that several people can view and edit.' \
    "$FIXTURE/features/index.md"
  grep -q '^\* \[invitation-responses.feature\](invitation-responses.feature) - Feature: ' \
    "$FIXTURE/features/shared-calendars/scenarios/index.md"
}

@test "a new document makes the index stale until it is regenerated" {
  cat > "$BUNDLE/ideas/task-reminders.md" <<'EOF'
---
type: idea
title: Task reminders
description: Remind people of calendar tasks before they are due.
status: draft
---

# Task reminders
EOF
  run python3 "$PROFILE" index --check "$BUNDLE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"ideas/index.md: stale"* ]]
  run python3 "$PROFILE" check "$BUNDLE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"ideas/index.md: stale"* ]]
  run python3 "$PROFILE" index "$BUNDLE"
  [ "$status" -eq 0 ]
  grep -q '(task-reminders.md) - Remind people' "$BUNDLE/ideas/index.md"
  run python3 "$PROFILE" check "$BUNDLE"
  [ "$status" -eq 0 ]
}

@test "a hand-edited or missing index fails the freshness check" {
  printf '%s\n' "* [Extra](extra.md) - added by hand" >> "$BUNDLE/research/index.md"
  rm "$BUNDLE/visions/index.md"
  run python3 "$PROFILE" index --check "$BUNDLE"
  echo "$output"
  [ "$status" -eq 1 ]
  [[ "$output" == *"research/index.md: stale"* ]]
  [[ "$output" == *"visions/index.md: missing"* ]]
  run python3 "$PROFILE" index "$BUNDLE"
  [ "$status" -eq 0 ]
  run python3 "$PROFILE" index --check "$BUNDLE"
  [ "$status" -eq 0 ]
}

@test "an empty directory gets an index with one empty headed section, which the checks require" {
  mkdir -p "$BUNDLE/empty" "$BUNDLE/ideas/later/nothing-yet"
  run python3 "$PROFILE" index --check "$BUNDLE"
  echo "$output"
  [ "$status" -eq 1 ]
  [[ "$output" == *"empty/index.md: missing"* ]]
  [[ "$output" == *"ideas/later/index.md: missing"* ]]
  [[ "$output" == *"ideas/later/nothing-yet/index.md: missing"* ]]
  run python3 "$PROFILE" check "$BUNDLE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"empty/index.md: missing"* ]]

  run python3 "$PROFILE" index "$BUNDLE"
  [ "$status" -eq 0 ]
  local dir
  for dir in empty ideas/later/nothing-yet; do
    [ "$(head -1 "$BUNDLE/$dir/index.md")" != "---" ]
    refute_grep -q '^\* ' "$BUNDLE/$dir/index.md"
    # OKF v0.3 section 8: an index body has at least one headed section.
    [ "$(grep -c '^# ' "$BUNDLE/$dir/index.md")" -eq 1 ]
    grep -qx '# Documents' "$BUNDLE/$dir/index.md"
  done
  grep -qxF '* [empty/](empty/)' "$BUNDLE/index.md"
  grep -qxF '* [nothing-yet/](nothing-yet/)' "$BUNDLE/ideas/later/index.md"
  run python3 "$PROFILE" check "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  upstream "$BUNDLE"
  [ "$status" -eq 0 ]

  # Emptying a directory keeps its index, regenerated with nothing listed.
  rm "$BUNDLE/research/market-context.md"
  run python3 "$PROFILE" index "$BUNDLE"
  [ "$status" -eq 0 ]
  [ -f "$BUNDLE/research/index.md" ]
  refute_grep -q '^\* ' "$BUNDLE/research/index.md"
  grep -qx '# Documents' "$BUNDLE/research/index.md"
}

@test "index escapes link labels and destinations" {
  printf '%s\n' '---' 'type: idea' 'title: "Handling ] in input"' 'description: Brackets in a title.' \
    'status: draft' '---' > "$BUNDLE/ideas/handling.md"
  printf '%s\n' '---' 'type: idea' 'title: "Use [brackets], \\ and *stars* or _lines_ in `code` <tags>"' \
    'description: More punctuation.' 'status: draft' '---' > "$BUNDLE/ideas/punctuation.md"
  printf '%s\n' 'sketch' > "$BUNDLE/ideas/notes (draft) [v2].txt"
  mkdir "$BUNDLE/ideas/a]b" && printf '%s\n' 'sketch' > "$BUNDLE/ideas/a]b/sketch.txt"
  printf '%s\n' '---' 'type: idea' 'title: "Q&amp;A, &copy; and ~~struck~~ text"' 'description: Entities.' \
    'status: draft' '---' > "$BUNDLE/ideas/entities.md"
  run python3 "$PROFILE" index "$BUNDLE"
  [ "$status" -eq 0 ]
  local index="$BUNDLE/ideas/index.md"
  cat "$index"
  grep -qxF '* [Handling \] in input](handling.md) - Brackets in a title.' "$index"
  grep -qxF '* [Use \[brackets\], \\ and \*stars\* or \_lines\_ in \`code\` \<tags\>](punctuation.md) - More punctuation.' "$index"
  grep -qxF '* [notes (draft) \[v2\].txt](notes%20%28draft%29%20%5Bv2%5D.txt)' "$index"
  grep -qxF '* [a\]b/](a%5Db/)' "$index"
  # An entity or a strikethrough run in a title shows as written.
  grep -qxF '* [Q\&amp;A, \&copy; and \~\~struck\~\~ text](entities.md) - Entities.' "$index"
}

@test "check rejects implementation code anywhere in the bundle" {
  local file
  for file in features/shared-calendars/sync.ts features/shared-calendars/scenarios/steps.PY \
      shaping/prototype.rs ideas/notify.sh research/client.go research/tool.pyw; do
    printf 'x\n' > "$BUNDLE/$file"
  done
  run python3 "$PROFILE" index "$BUNDLE"
  [ "$status" -eq 0 ]
  run python3 "$PROFILE" check "$BUNDLE"
  echo "$output"
  [ "$status" -eq 1 ]
  for file in features/shared-calendars/sync.ts features/shared-calendars/scenarios/steps.PY \
      shaping/prototype.rs ideas/notify.sh research/client.go research/tool.pyw; do
    [[ "$output" == *"$file: implementation code; it lives outside docs/product/"* ]] \
      || { echo "not reported: $file" >&2; return 1; }
  done
  [[ "$output" == *"6 profile problems"* ]]
  grep -qF 'that no implementation code file sits in the bundle' <<< "$(joined "$REF")"
}

@test "check allows scenarios and document assets in the bundle" {
  printf '<svg/>\n' > "$BUNDLE/features/shared-calendars/flow.svg"
  printf 'png\n' > "$BUNDLE/features/shared-calendars/screen.png"
  printf 'a,b\n' > "$BUNDLE/research/survey.csv"
  printf '{}\n' > "$BUNDLE/research/responses.json"
  run python3 "$PROFILE" index "$BUNDLE"
  [ "$status" -eq 0 ]
  run python3 "$PROFILE" check "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  ls "$BUNDLE"/features/shared-calendars/scenarios/*.feature
}

@test "index and check never read through a symbolic link that leaves the bundle" {
  mkdir -p "$WORK/outside" "$BUNDLE/shaping/shared-calendars--leak"
  printf '%s\n' '---' 'type: idea' 'title: Outside secret' 'description: Leaked description.' \
    'status: draft' '---' > "$WORK/outside/secret.md"
  printf '%s\n' 'Feature: Leaked scenario' > "$WORK/outside/secret.feature"
  ln -s "$WORK/outside/secret.md" "$BUNDLE/ideas/leak.md"
  ln -s ../../../outside/secret.md "$BUNDLE/shaping/shared-calendars--leak/leak.md"
  ln -s "$WORK/outside/secret.feature" "$BUNDLE/features/shared-calendars/scenarios/leak.feature"
  ln -s "$WORK/outside" "$BUNDLE/research/elsewhere"
  run python3 "$PROFILE" index "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  refute_grep -qE 'Outside secret|Leaked' <<< "$(find "$BUNDLE" -name index.md -type f -exec cat {} +)"
  refute_grep -q 'leak.md' "$BUNDLE/ideas/index.md"
  refute_grep -q 'elsewhere' "$BUNDLE/research/index.md"
  [[ "$output" == *"skipped ideas/leak.md: a symbolic link that resolves outside the bundle"* ]]
  run python3 "$PROFILE" check "$BUNDLE"
  echo "$output"
  [ "$status" -eq 1 ]
  local rel
  for rel in ideas/leak.md shaping/shared-calendars--leak/leak.md \
      features/shared-calendars/scenarios/leak.feature research/elsewhere; do
    [[ "$output" == *"$rel: a symbolic link that resolves outside the bundle"* ]] \
      || { echo "$rel not reported" >&2; return 1; }
  done
  refute_grep -qE 'Outside secret|Leaked' <<< "$output"
}

@test "index never writes through a symbolic-link index.md" {
  mkdir -p "$WORK/outside"
  printf '%s\n' 'outside text' > "$WORK/outside/target.md"
  cp "$WORK/outside/target.md" "$WORK/target.orig"
  cp "$BUNDLE/ideas/offline-calendars.md" "$WORK/idea.orig"
  rm "$BUNDLE/ideas/index.md" "$BUNDLE/research/index.md"
  ln -s "$WORK/outside/target.md" "$BUNDLE/ideas/index.md"
  ln -s ../ideas/offline-calendars.md "$BUNDLE/research/index.md"
  printf '%s\n' '* stale' >> "$BUNDLE/visions/index.md"
  run python3 "$PROFILE" index "$BUNDLE"
  echo "$output"
  [ "$status" -eq 1 ]
  [[ "$output" == *"ideas/index.md: a symbolic link; an index.md must be a regular file"* ]]
  [[ "$output" == *"research/index.md: a symbolic link; an index.md must be a regular file"* ]]
  [[ "$output" == *"wrote nothing"* ]]
  refute_grep -q Traceback <<< "$output"
  cmp "$WORK/target.orig" "$WORK/outside/target.md"
  cmp "$WORK/idea.orig" "$BUNDLE/ideas/offline-calendars.md"
  # Nothing is written while any index is unsafe.
  grep -qx '\* stale' "$BUNDLE/visions/index.md"
  run python3 "$PROFILE" index --check "$BUNDLE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"ideas/index.md: a symbolic link"* ]]
  run python3 "$PROFILE" check "$BUNDLE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"research/index.md: a symbolic link"* ]]
  refute_grep -q 'outside text' <<< "$output"

  # A dangling symbolic link is refused too, not created through.
  rm -rf "$BUNDLE" && cp -R "$FIXTURE" "$BUNDLE"
  rm "$BUNDLE/visions/index.md"
  ln -s "$WORK/outside/new.md" "$BUNDLE/visions/index.md"
  run python3 "$PROFILE" index "$BUNDLE"
  [ "$status" -eq 1 ]
  [ ! -e "$WORK/outside/new.md" ]

  # The root index too: its front matter is not read through the link.
  rm -rf "$BUNDLE" && cp -R "$FIXTURE" "$BUNDLE"
  printf '%s\n' '---' 'okf_version: "0.3"' 'title: Outside root' '---' > "$WORK/outside/root.md"
  rm "$BUNDLE/index.md" && ln -s "$WORK/outside/root.md" "$BUNDLE/index.md"
  run python3 "$PROFILE" index "$BUNDLE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"index.md: a symbolic link"* ]]
  run python3 "$PROFILE" check "$BUNDLE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"index.md: a symbolic link"* ]]
}

@test "a symbolic link at the bundle root, or above it in the project, is refused" {
  mkdir -p "$WORK/outside"
  cp "$BUNDLE/ideas/index.md" "$WORK/ideas-index.orig"
  printf '%s\n' '* stale' >> "$BUNDLE/ideas/index.md"
  ln -s "$BUNDLE" "$WORK/outside/product"
  local cmd
  for cmd in check index "index --check"; do
    # $cmd splits on purpose: "index --check" is two words.
    run python3 "$PROFILE" $cmd "$WORK/outside/product"
    echo "$output"
    [ "$status" -eq 2 ] || { echo "$cmd followed the link" >&2; return 1; }
    [[ "$output" == *"outside/product: a symbolic link; pass the bundle's real path"* ]]
  done
  grep -qx '\* stale' "$BUNDLE/ideas/index.md"

  # A symbolic link above the bundle, inside the project, is refused too.
  mkdir -p "$WORK/project/real"
  mv "$BUNDLE" "$WORK/project/real/product"
  ln -s real "$WORK/project/docs"
  cd "$WORK/project"
  run python3 "$PROFILE" check docs/product
  echo "$output"
  [ "$status" -eq 2 ]
  [[ "$output" == *"docs: a symbolic link"* ]]
  run python3 "$PROFILE" index docs/product
  [ "$status" -eq 2 ]
  grep -qx '\* stale' "$WORK/project/real/product/ideas/index.md"
  # The real path still works.
  run python3 "$PROFILE" index real/product
  [ "$status" -eq 0 ]
  cmp "$WORK/ideas-index.orig" "$WORK/project/real/product/ideas/index.md"
}

@test "index skips dot directories" {
  mkdir "$BUNDLE/.drafts"
  printf '%s\n' '---' 'type: idea' '---' > "$BUNDLE/.drafts/x.md"
  run python3 "$PROFILE" index "$BUNDLE"
  [ "$status" -eq 0 ]
  [ ! -e "$BUNDLE/.drafts/index.md" ]
  refute_grep -q '.drafts' "$BUNDLE/index.md"
}

# --- Profile checks ---

@test "a type outside the closed list fails the profile but passes the upstream validator" {
  set_key "$BUNDLE/roadmap.md" type roadmap
  python3 "$PROFILE" index "$BUNDLE" >/dev/null
  run python3 "$PROFILE" check "$BUNDLE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"roadmap.md: type 'roadmap' is not in the closed type list"* ]]
  upstream "$BUNDLE"
  [ "$status" -eq 0 ]
}

@test "an untyped document fails, but README.md, AGENTS.md and CONTEXT.md keep their roles" {
  printf '%s\n' '# Notes' 'Loose notes.' > "$BUNDLE/notes.md"
  python3 "$PROFILE" index "$BUNDLE" >/dev/null
  run python3 "$PROFILE" check "$BUNDLE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"notes.md: no type"* ]]
  refute_grep -qE '^(README|AGENTS|CONTEXT)\.md:' <<< "$output"
}

@test "README.md and AGENTS.md are never concepts, even with concept-like front matter" {
  local file
  for file in README.md AGENTS.md; do
    rm -rf "$BUNDLE" && cp -R "$FIXTURE" "$BUNDLE"
    printf '%s\n' '---' 'type: research-note' 'title: Posing as a concept' \
        'description: A guidance file with concept metadata.' 'status: stable' '---' \
      | cat - "$FIXTURE/$file" > "$BUNDLE/$file"
    run python3 "$PROFILE" index "$BUNDLE"
    [ "$status" -eq 0 ]
    refute_grep -q 'Posing as a concept' "$BUNDLE/index.md"
    grep -q "^\* \[$file\]($file) - " "$BUNDLE/index.md" \
      || { echo "$file is not under Other files" >&2; cat "$BUNDLE/index.md" >&2; return 1; }
    run python3 "$PROFILE" check "$BUNDLE"
    [ "$status" -eq 1 ] || { echo "$file with a type passed" >&2; return 1; }
    [[ "$output" == *"$file: not a concept; remove its type"* ]] || { echo "$output" >&2; return 1; }
  done
}

@test "status must match the path" {
  # file|wrong status|status the path gives
  local row file wrong want
  for row in \
      "ideas/offline-calendars.md|stable|draft" \
      "shaping/shared-calendars--decline-with-note/PRD.md|stable|draft" \
      "features/shared-calendars/changes/invite-expiry/TRD.md|draft|stable" \
      "features/shared-calendars/changes/archive/2026-09-14-event-invitations/PRD.md|stable|deprecated" \
      "features/shared-calendars/shared-calendars-spec.md|draft|stable" \
      "features/shared-calendars/stories/US-001-respond-to-invitation.md|draft|stable" \
      "constitution.md|draft|stable" \
      "visions/vision-v1.0.0.md|stable|deprecated" \
      "research/market-context.md|draft|stable" \
      "open-questions.md|deprecated|stable"; do
    IFS='|' read -r file wrong want <<< "$row"
    rm -rf "$BUNDLE" && cp -R "$FIXTURE" "$BUNDLE"
    set_key "$BUNDLE/$file" status "$wrong"
    run python3 "$PROFILE" check "$BUNDLE"
    [ "$status" -eq 1 ] || { echo "$file with status $wrong passed" >&2; return 1; }
    [[ "$output" == *"$file: status '$wrong' does not match the path, which gives '$want'"* ]] \
      || { echo "$output" >&2; return 1; }
  done
}

@test "type, title, description and status are required" {
  local key
  for key in title description status; do
    rm -rf "$BUNDLE" && cp -R "$FIXTURE" "$BUNDLE"
    drop_key "$BUNDLE/research/market-context.md" "$key"
    python3 "$PROFILE" index "$BUNDLE" >/dev/null
    run python3 "$PROFILE" check "$BUNDLE"
    [ "$status" -eq 1 ] || { echo "missing $key passed" >&2; return 1; }
    [[ "$output" == *"research/market-context.md: $key is missing"* ]] || { echo "$output" >&2; return 1; }
  done
}

@test "a vision document other than vision.md and its archived versions needs the companion tag" {
  drop_key "$BUNDLE/vision-experience.md" tags
  sed -i.bak '/^- companion$/d' "$BUNDLE/vision-experience.md" && rm -f "$BUNDLE/vision-experience.md.bak"
  run python3 "$PROFILE" check "$BUNDLE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"vision-experience.md: a vision companion carries the tag 'companion'"* ]]
}

@test "tags are a YAML list" {
  set_key "$BUNDLE/features/shared-calendars/invitations.md" tags "workflow, data"
  sed -i.bak '/^- workflow$/d' "$BUNDLE/features/shared-calendars/invitations.md"
  rm -f "$BUNDLE/features/shared-calendars/invitations.md.bak"
  run python3 "$PROFILE" check "$BUNDLE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"invitations.md: tags is a YAML list"* ]]
}

@test "front matter is read as YAML: a null value is missing" {
  local key
  for key in title description status; do
    rm -rf "$BUNDLE" && cp -R "$FIXTURE" "$BUNDLE"
    set_key "$BUNDLE/research/market-context.md" "$key" null
    python3 "$PROFILE" index "$BUNDLE" >/dev/null
    run python3 "$PROFILE" check "$BUNDLE"
    [ "$status" -eq 1 ] || { echo "$key: null passed" >&2; return 1; }
    [[ "$output" == *"research/market-context.md: $key is missing"* ]] || { echo "$output" >&2; return 1; }
  done
}

@test "front matter is read as YAML: a quoted comma does not split a tag" {
  drop_key "$BUNDLE/vision-experience.md" tags
  sed -i.bak '/^- companion$/d' "$BUNDLE/vision-experience.md" && rm -f "$BUNDLE/vision-experience.md.bak"
  set_key "$BUNDLE/vision-experience.md" tags '["x, companion, y"]'
  run python3 "$PROFILE" check "$BUNDLE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"vision-experience.md: a vision companion carries the tag 'companion'"* ]]
}

@test "front matter is read as YAML: comments after quoted values are ignored" {
  set_key "$BUNDLE/ideas/offline-calendars.md" type '"idea" # an early sketch'
  set_key "$BUNDLE/ideas/offline-calendars.md" status "'draft' # the path gives draft"
  run python3 "$PROFILE" check "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
}

@test "front matter is read as YAML: a non-string value, a repeated key and invalid YAML are reported" {
  set_key "$BUNDLE/research/market-context.md" title 2026
  printf '%s\n' '---' 'type: idea' 'type: idea' 'title: Twice' 'description: Twice.' 'status: draft' '---' \
    > "$BUNDLE/ideas/twice.md"
  printf '%s\n' '---' 'type: idea' 'title: [unclosed' '---' > "$BUNDLE/ideas/invalid.md"
  run python3 "$PROFILE" check "$BUNDLE"
  echo "$output"
  [ "$status" -eq 1 ]
  [[ "$output" == *"research/market-context.md: title is not a string"* ]]
  [[ "$output" == *"ideas/twice.md: front matter repeats the key 'type'"* ]]
  [[ "$output" == *"ideas/invalid.md: front matter is not valid YAML"* ]]
  refute_grep -q Traceback <<< "$output"
}

@test "front matter is read with the YAML 1.2 core schema: no YAML 1.1 booleans, dates or sexagesimals" {
  local file="$BUNDLE/research/market-context.md" value
  for value in On off yes No y 2026-12-01 "2026-12-01 10:00:00" 1:30 0b101; do
    rm -rf "$BUNDLE" && cp -R "$FIXTURE" "$BUNDLE"
    set_key "$file" title "$value"
    run python3 "$PROFILE" index "$BUNDLE"
    [ "$status" -eq 0 ] || { echo "index, title $value: $output" >&2; return 1; }
    grep -qxF "* [$value](market-context.md) - $(sed -n 's/^description: //p' "$file")" "$BUNDLE/research/index.md" \
      || { echo "title $value not listed as written" >&2; cat "$BUNDLE/research/index.md" >&2; return 1; }
    run python3 "$PROFILE" check "$BUNDLE"
    [ "$status" -eq 0 ] || { echo "check, title $value: $output" >&2; return 1; }
  done
  # The core schema's own booleans, integers, floats and nulls keep their types.
  for value in true FALSE 2026 0x1F 0o17 1.5 .inf; do
    rm -rf "$BUNDLE" && cp -R "$FIXTURE" "$BUNDLE"
    set_key "$file" title "$value"
    run python3 "$PROFILE" check "$BUNDLE"
    [ "$status" -eq 1 ] || { echo "title $value passed as a string" >&2; return 1; }
    [[ "$output" == *"research/market-context.md: title is not a string"* ]] || { echo "$output" >&2; return 1; }
  done
  for value in '~' Null; do
    rm -rf "$BUNDLE" && cp -R "$FIXTURE" "$BUNDLE"
    set_key "$file" title "$value"
    run python3 "$PROFILE" check "$BUNDLE"
    [[ "$output" == *"research/market-context.md: title is missing"* ]] || { echo "title $value: $output" >&2; return 1; }
  done
  # Repeated keys are still refused.
  rm -rf "$BUNDLE" && cp -R "$FIXTURE" "$BUNDLE"
  printf '%s\n' '---' 'type: idea' 'title: On' 'description: Twice.' 'title: Off' 'status: draft' '---' > "$BUNDLE/ideas/twice.md"
  run python3 "$PROFILE" check "$BUNDLE"
  [[ "$output" == *"ideas/twice.md: front matter repeats the key 'title'"* ]]
}

@test "the bundle root must declare okf_version \"0.3\"" {
  local value
  for value in '"0.2"' '0.3' ''; do
    rm -rf "$BUNDLE" && cp -R "$FIXTURE" "$BUNDLE"
    if [ -n "$value" ]; then set_key "$BUNDLE/index.md" okf_version "$value"; else drop_key "$BUNDLE/index.md" okf_version; fi
    run python3 "$PROFILE" check "$BUNDLE"
    [ "$status" -eq 1 ] || { echo "okf_version $value passed" >&2; return 1; }
    [[ "$output" == *'index.md: the bundle root declares okf_version: "0.3"'* ]] || { echo "$output" >&2; return 1; }
  done
}

@test "front matter that does not close is reported, not a crash" {
  printf '%s\n' '---' 'type: idea' 'title: Broken' > "$BUNDLE/ideas/broken.md"
  run python3 "$PROFILE" check "$BUNDLE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"ideas/broken.md: front matter opens with '---' but has no closing '---' line"* ]]
  refute_grep -q Traceback <<< "$output"
}

@test "usage errors exit 2" {
  run python3 "$PROFILE" check "$WORK/missing"
  [ "$status" -eq 2 ]
  run python3 "$PROFILE" frobnicate "$BUNDLE"
  [ "$status" -eq 2 ]
}

# --- Reserved-file formats, checked by the upstream validator ---

@test "upstream validator rejects front matter on a lower index.md or a log.md, and dated event headings" {
  printf '%s\n' '---' 'title: Ideas' '---' | cat - "$FIXTURE/ideas/index.md" > "$BUNDLE/ideas/index.md"
  upstream "$BUNDLE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"ideas/index.md:1: error E004"* ]]

  rm -rf "$BUNDLE" && cp -R "$FIXTURE" "$BUNDLE"
  printf '%s\n' '---' 'type: log' '---' | cat - "$FIXTURE/features/log.md" > "$BUNDLE/features/log.md"
  upstream "$BUNDLE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"features/log.md:1: error E006"* ]]

  rm -rf "$BUNDLE" && cp -R "$FIXTURE" "$BUNDLE"
  printf '%s\n' '' '## 2027-01-05 Ratified: invite-expiry' >> "$BUNDLE/features/shared-calendars/log.md"
  upstream "$BUNDLE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"error E005"* ]]
}
