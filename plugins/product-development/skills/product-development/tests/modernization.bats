#!/usr/bin/env bats

# Tests for modernization: the reference that converts a feature folder
# written with skill 0.1.0 into a feature bundle, the profile-check rule for
# archived originals, and the synthetic 0.1.0 fixture with its converted
# result. The conversion is the maintainer's work, so the fixture's expected
# state is written by hand; these tests check it against the start state.

# The suite imports tests/helpers/deltas.py; never leave a bytecode cache
# beside it.
export PYTHONDONTWRITEBYTECODE=1

SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../../.." && pwd)"
REF="$SCRIPT_DIR/references/modernization.md"
PROFILE="$SCRIPT_DIR/scripts/okf-profile.py"
OPEN_QUESTIONS="$SCRIPT_DIR/scripts/open-questions.py"
VALIDATOR="$SCRIPT_DIR/tests/vendor/okf/validate.py"
DELTAS="$SCRIPT_DIR/tests/helpers/deltas.py"
FIXTURE="$SCRIPT_DIR/tests/fixtures/modernization"
START="$FIXTURE/start"
EXPECTED="$FIXTURE/expected"
OLD="$START/docs/product/features/event-reminders"
BUNDLE_EXPECTED="$EXPECTED/docs/product"
FEATURE="$BUNDLE_EXPECTED/features/event-reminders"
ARCHIVE="$FEATURE/changes/archive/2026-04-20-initial"
SHAPING="$BUNDLE_EXPECTED/shaping/event-reminders--sms-reminders"
RESEARCH="$BUNDLE_EXPECTED/research/2026-03-16-reminder-survey.md"
# A second 0.1.0 feature folder, not yet converted.
OTHER_OLD="$START/docs/product/features/calendar-sharing"
OTHER="$BUNDLE_EXPECTED/features/calendar-sharing"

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

# The text of one numbered step of the reference, wrapped lines joined. A
# heading inside a code fence doesn't end the step.
step() {
  awk -v n="$1" '
    /^(```|~~~)/ { fence = !fence }
    !fence && /^##/ { on = ($0 ~ "^### " n "\\. ") }
    on' "$REF" | tr -s '\n ' '  '
}

# Prints the rows of a 0.1.0 changelog table as Date|Change|Rationale.
changelog_rows() {
  sed -n '/^## Changelog$/,$p' "$1" | grep -E '^\| [0-9]{4}-[0-9]{2}-[0-9]{2} \|' |
    sed -E 's/^\| *//; s/ *\|$//; s/ *\| */|/g'
}

# Prints the entries of a delta, as the delta helper parses them, one per
# line: SECTION|UNIT|KIND.
delta_entries() {
  python3 -B - "$SCRIPT_DIR/tests/helpers" "$1" <<'EOF'
import sys
from pathlib import Path
sys.path.insert(0, sys.argv[1])
import deltas
for e in deltas.parse_delta(Path(sys.argv[2])):
    print(f"{e['section']}|{e['unit']}|{e['kind']}")
EOF
}

# Prints one field of one delta entry, as the delta helper parses it:
# delta_field DELTA SECTION UNIT FIELD. Fails when there is no such entry.
delta_field() {
  python3 -B - "$SCRIPT_DIR/tests/helpers" "$@" <<'EOF'
import sys
from pathlib import Path
sys.path.insert(0, sys.argv[1])
import deltas
delta, section, unit, field = sys.argv[2:6]
for e in deltas.parse_delta(Path(delta)):
    if e["section"] == section and e["unit"] == unit and field in e["fields"]:
        print(e["fields"][field])
        sys.exit(0)
sys.exit(1)
EOF
}

# Prints each entry of a feature log on one line, its parts joined by tabs:
# the date heading, the entry's first line and each sub-bullet.
log_entries() {
  awk '
    /^## / { if (e != "") print e; e = ""; date = substr($0, 4); next }
    /^- / { if (e != "") print e; e = date "\t" $0; next }
    /^  - / { if (e != "") e = e "\t" $0; next }
    END { if (e != "") print e }
  ' "$1"
}

# Fails unless LOG has exactly one Recorded in 0.1.0 entry for each row of
# the original PRD's and TRD's changelogs, under the row's date, naming the
# document whose changelog held it and, within that same entry, its
# rationale; and no other Recorded in 0.1.0 entries.
check_log_rows() {
  local log="$1" doc date change rationale want entries rows=0
  entries=$(log_entries "$log")
  for doc in PRD TRD; do
    while IFS='|' read -r date change rationale; do
      rows=$((rows + 1))
      want="$date"$'\t'"- **Recorded in 0.1.0:** $change"$'\t'"  - Document: $doc changelog, [archived](changes/archive/2026-04-20-initial/$doc.md)"
      [ "$rationale" = "—" ] || want="$want"$'\t'"  - Reason: $rationale"
      [ "$(grep -cxF -- "$want" <<< "$entries")" -eq 1 ] || { echo "missing entry: $doc $date $change" >&2; return 1; }
    done <<< "$(changelog_rows "$OLD/$doc.md")"
  done
  [ "$(grep -c $'\t''- \*\*Recorded in 0\.1\.0:\*\* ' <<< "$entries")" -eq "$rows" ] || { echo "unexpected Recorded in 0.1.0 entries" >&2; return 1; }
}

# Fails unless the parsed delta adds FR-5 with the text carried forward
# from the original FR-4.
check_sms_delta() {
  local text fr4
  text=$(delta_field "$1" ADDED FR-5 Text) || { echo "no ADDED FR-5 entry" >&2; return 1; }
  fr4=$(sed -n 's/^| FR-4 | \(.*\) | Could |$/\1/p' "$OLD/PRD.md")
  [ -n "$fr4" ]
  [ "$(head -1 <<< "$text")" = "### FR-5 SMS reminders" ] || { echo "FR-5 heading: $text" >&2; return 1; }
  grep -qF -- "$fr4" <<< "$text" || { echo "FR-5 text lacks FR-4: $text" >&2; return 1; }
  [ "$(delta_field "$1" ADDED FR-5 Section)" = "Requirements" ]
}

# Prints a file without its front matter block and the blank line after it.
body() {
  sed '1,/^---$/d' "$1" | sed '1{/^$/d;}'
}

# Prints a scenario file without the scenarios that mention SMS.
without_sms_scenarios() {
  awk -v RS= -v ORS='\n\n' '!/SMS/' "$1"
}

# Copies the converted bundle and generates its indexes in the scope of the
# conversion, as the reference's finishing commands do; sets BUNDLE.
indexed_bundle() {
  BUNDLE="$WORK/product"
  cp -R "$BUNDLE_EXPECTED" "$BUNDLE"
  run python3 "$PROFILE" index --pending calendar-sharing "$BUNDLE"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
}

# Runs the commands of the reference's finishing block on BUNDLE, for the
# event-reminders conversion, after regenerating the open-questions index
# as step 4 does. Fails on the first command that fails.
finish_conversion() {
  run python3 "$OPEN_QUESTIONS" index --pending calendar-sharing "$BUNDLE"
  [ "$status" -eq 0 ] || { echo "open-questions index: $output" >&2; return 1; }
  run python3 "$PROFILE" index --pending calendar-sharing "$BUNDLE"
  [ "$status" -eq 0 ] || { echo "profile index: $output" >&2; return 1; }
  run python3 "$PROFILE" check --pending calendar-sharing "$BUNDLE"
  [ "$status" -eq 0 ] || { echo "profile check: $output" >&2; return 1; }
  run python3 "$VALIDATOR" "$BUNDLE"
  [ "$status" -eq 0 ] || { echo "validator: $output" >&2; return 1; }
  run python3 "$OPEN_QUESTIONS" check --pending calendar-sharing "$BUNDLE"
  [ "$status" -eq 0 ] || { echo "open-questions check: $output" >&2; return 1; }
}

# A minimal bundle with one feature, for the archived-originals rule.
small_bundle() {
  BUNDLE="$WORK/small"
  mkdir -p "$BUNDLE/features/demo"
  cat > "$BUNDLE/features/demo/demo-spec.md" <<'EOF'
---
type: feature-spec-overview
title: Demo
description: A demo feature.
status: stable
---

# Demo
EOF
}

# Adds a modernized archive to the small bundle: the original PRD and TRD,
# with no front matter, in a dated -initial archive with no deltas/, and a
# feature log whose Modernized entry links that archive.
modernized_archive() {
  local archive="$BUNDLE/features/demo/changes/archive/2026-04-20-initial"
  mkdir -p "$archive"
  printf '# Demo PRD\n\n**Status:** Implemented\n' > "$archive/PRD.md"
  printf '# Demo TRD\n\n**Status:** Implemented\n' > "$archive/TRD.md"
  cat > "$BUNDLE/features/demo/log.md" <<'EOF'
# Feature log: demo

## 2026-12-02

- **Modernized:** demo
  - Archive: [2026-04-20-initial](changes/archive/2026-04-20-initial/), the original PRD and TRD
EOF
}

# Converts the second feature folder in BUNDLE, the last one left, in the
# fewest steps the profile accepts: the originals archived byte for byte, an
# overview, and a log whose Modernized entry links the archive.
convert_other() {
  local feature="$BUNDLE/features/calendar-sharing" date="${1:-2026-03-02}"
  mkdir -p "$feature/changes/archive/$date-initial"
  mv "$feature/PRD.md" "$feature/TRD.md" "$feature/changes/archive/$date-initial/"
  cat > "$feature/calendar-sharing-spec.md" <<'EOF'
---
type: feature-spec-overview
title: Calendar sharing
description: A member shares a calendar with other people, who see its events.
status: stable
---

# Calendar sharing
EOF
  cat > "$feature/log.md" <<EOF
# Feature log: calendar-sharing

## 2026-12-09

- **Modernized:** calendar-sharing
  - Archive: [$date-initial](changes/archive/$date-initial/), the original PRD and TRD, byte for byte and without front matter
EOF
}

# Adds a feature converted earlier to BUNDLE, beside the one being converted:
# an overview whose open design question blocks a change to event-reminders.
converted_earlier() {
  CONVERTED="$BUNDLE/features/event-invitations"
  mkdir -p "$CONVERTED"
  cat > "$CONVERTED/event-invitations-spec.md" <<'EOF'
---
type: feature-spec-overview
title: Event invitations
description: A member invites people to an event on a shared calendar.
status: stable
---

# Event invitations

## Open Questions

| ID | Question | Blocking level | Blocks | Resolution | Deferred to | Approval |
|----|----------|----------------|--------|------------|-------------|----------|
| <a name="oq-1"></a>OQ-1 | Does an invitee get the event's reminders before accepting? | design | event-reminders/invitee-reminders | maintainer decision | — | — |
EOF
}

# --- The modernization reference ---

@test "modernization reference documents the seven steps in order" {
  [ -f "$REF" ]
  local steps
  steps=$(grep -n '^### [1-7]\. ' "$REF" | cut -d: -f2-)
  [ "$steps" = "$(printf '%s\n' \
    '### 1. Archive the originals' \
    '### 2. Derive the feature spec from what shipped' \
    '### 3. Rule on each mismatch' \
    '### 4. Carry the unbuilt work forward' \
    '### 5. Convert the history' \
    '### 6. Move plans out' \
    '### 7. Retire artifacts with approval')" ]
  grep -q "one feature folder at a time" <<< "$(joined "$REF")"
}

@test "step 1 archives the originals byte for byte, without front matter, skipped by the profile checks" {
  local text
  text=$(step 1)
  grep -qF 'changes/archive/YYYY-MM-DD-initial/' <<< "$text"
  grep -q "byte for byte" <<< "$text"
  grep -q "first change" <<< "$text"
  grep -q "no OKF front matter" <<< "$text"
  grep -q "not concepts" <<< "$text"
  grep -q "skip them" <<< "$text"
  grep -q "generated \`index.md\` lists them" <<< "$text"
  grep -q "feature-log entry records the move" <<< "$text"
}

@test "step 1 dates the archive without a Created header from the initial changelog row, else the creation commit" {
  local text
  text=$(step 1)
  grep -qF "the PRD's \`**Created:**\` header" <<< "$text"
  grep -q "the date of the changelog's initial row" <<< "$text"
  grep -q "else the date of the commit that created the PRD" <<< "$text"
  grep -qF 'git log --diff-filter=A --follow --format=%as' <<< "$text"
}

@test "step 2 derives the feature spec from shipped behavior only, with stable IDs" {
  local text
  text=$(step 2)
  grep -q "from the code and the original documents" <<< "$text"
  grep -q "shipped behavior only" <<< "$text"
  grep -q "stable ID" <<< "$text"
}

@test "step 2 applies the rulings to stories and scenarios and splits what shipped in part" {
  local text
  text=$(step 2)
  grep -q "Each mismatch ruling applies to stories and scenarios" <<< "$text"
  grep -q "A story or scenario file that shipped only in part is split" <<< "$text"
  grep -q "deferred acceptance criteria" <<< "$text"
  grep -qF 'apps/{surface}/docs/features/{feature}/scenarios/' <<< "$text"
  grep -qF '`## App-local scenario files`' <<< "$text"
  # "Moves unchanged" holds only for a file that shipped in full and agrees with the code.
  grep -q "shipped in full and agrees with the code moves unchanged" <<< "$text"
  text=$(step 3)
  grep -q "every story and scenario that asserts it" <<< "$text"
  text=$(step 4)
  grep -q "List every story and scenario file the change carries in its delta" <<< "$text"
  grep -qF '`MODIFIED`, with the feature-root file as base text' <<< "$text"
}

@test "step 3 has the maintainer rule on each mismatch, logged, with an ADR when consequential" {
  local text
  text=$(step 3)
  grep -q "the maintainer decides which is right" <<< "$text"
  grep -q "Each ruling becomes a feature-log entry" <<< "$text"
  grep -q "consequential one also becomes an ADR" <<< "$text"
}

@test "step 4 carries unbuilt work forward as one change in shaping/, without 0.1.0 approval" {
  local text
  text=$(step 4)
  grep -q "never shipped become one change in \`shaping/\`" <<< "$text"
  grep -q "deltas against the new spec" <<< "$text"
  grep -q "Approval under 0.1.0 doesn't carry over" <<< "$text"
  grep -q "only through its own promotion PR" <<< "$text"
}

@test "step 4 moves live open questions, rebases inbound links and regenerates the index" {
  local text
  text=$(step 4)
  grep -q "Rebase every inbound link to a moved question" <<< "$text"
  grep -qF '../PRD.md#oq-1' <<< "$text"
  grep -qF 'open-questions.py" index --pending {unconverted} docs/product' <<< "$text"
  # History never blocks a live check: the archived originals' own links
  # are not followed, and they are never edited; links into them are.
  grep -q "doesn't follow the question links inside the archived originals" <<< "$text"
  grep -q "never fails a check" <<< "$text"
  grep -q "don't edit them" <<< "$text"
  grep -q "A live document's link into the archive is checked like any other" <<< "$text"
  refute_grep -q "as an open decision" <<< "$text"
}

@test "step 5 converts changelogs, decision ledgers and market details" {
  local text
  text=$(step 5)
  grep -q "Changelog rows become \`log.md\` entries" <<< "$text"
  grep -q "Decision-ledger files become ADRs, for consequential decisions, or feature-log entries, for the rest" <<< "$text"
  grep -qF 'docs/product/research/' <<< "$text"
  grep -q "Market and positioning details go to research notes" <<< "$text"
}

@test "step 6 moves plans out of the repository after saving what is durable" {
  local text
  text=$(step 6)
  grep -q "leave the repository" <<< "$text"
  grep -q "Anything durable in them goes to the feature spec, an ADR or the log first" <<< "$text"
}

@test "step 7 retires each artifact only with the maintainer's approval, once its content lives elsewhere" {
  local text
  text=$(step 7)
  grep -q "The maintainer approves each retirement" <<< "$text"
  grep -q "retires only once its content is in the feature spec" <<< "$text"
  grep -q "retires once its content is in a shaping document, an ADR or the log" <<< "$text"
}

@test "the reference checks each conversion in scope, and the whole bundle after the last one" {
  local text
  text=$(joined "$REF")
  grep -qF 'okf-profile.py" check --pending {unconverted} docs/product' <<< "$text"
  grep -q "skip only the feature folders they name" <<< "$text"
  grep -q "After the last conversion, run the whole-bundle commands" <<< "$text"
  grep -qF 'okf-profile.py" check docs/product' <<< "$text"
  grep -qF 'okf-validate.py docs/product' <<< "$text"
}

@test "a folder in which nothing shipped stays unconverted, its originals kept, until the maintainer rules" {
  local text
  text=$(joined "$REF")
  grep -q "If nothing in the folder shipped, it stays unconverted" <<< "$text"
  grep -qF "named with \`--pending\`" <<< "$text"
  grep -q "until the maintainer rules where its originals are preserved" <<< "$text"
  grep -q "Nothing retires or rewrites its originals" <<< "$text"
  # Once ruled, its requirements are shaped as the feature's first change.
  grep -q "the feature's first change" <<< "$text"
  grep -q "no \`x-amends\`" <<< "$text"
  grep -q "no existing spec as their base" <<< "$text"
  # No default that retires the originals.
  refute_grep -q "originals retire under step 7" <<< "$text"
}

@test "setup reconciles the AGENTS.md and README.md that 0.1.0 installed, keeping the project's guidance" {
  local text
  text=$(joined "$REF")
  grep -qF 'Reconcile `docs/product/AGENTS.md` and `docs/product/README.md`' <<< "$text"
  grep -q "never overwrites them" <<< "$text"
  grep -q "keeping the project's own guidance" <<< "$text"
  grep -qF 'templates/AGENTS.md.tmpl' <<< "$text"
}

@test "finishing shows the validator with index and check, and when the board item reaches Shaping" {
  # The first command block of the finishing section.
  local block
  block=$(awk '
    /^## / { on = ($0 == "## Finishing the modernization PR") }
    on && /^```/ { if (inside) exit; inside = 1; next }
    on && inside' "$REF")
  grep -qF 'okf-profile.py" index --pending {unconverted} docs/product' <<< "$block"
  refute_grep -qF 'okf-profile.py" index docs/product' <<< "$block"
  grep -qF 'okf-profile.py" check --pending {unconverted} docs/product' <<< "$block"
  grep -qF 'python3 /tmp/okf-validate.py docs/product' <<< "$block"
  grep -qF 'open-questions.py" check --pending {unconverted} docs/product' <<< "$block"
  local text
  text=$(joined "$REF")
  grep -q "gets an item in Shaping after the modernization PR merges" <<< "$text"
  grep -q "once the maintainer approves the board write" <<< "$text"
  grep -qF '[board-mapping.md](board-mapping.md#board-moves)' <<< "$text"
}

@test "engineering references stay outside docs/product/" {
  grep -q "stay outside \`docs/product/\`" <<< "$(joined "$REF")"
}

@test "the reference uses the glossary's terms and names no real project" {
  local text
  text=$(joined "$REF")
  grep -q "CONTEXT.md" <<< "$text"
  # The glossary avoids "migration" and "upgrade" for modernization.
  refute_grep -qiE "\bmigrat|\bupgrad" "$REF"
  refute_grep -qiE "\bphase\b" "$REF"
  # Every feature it names is one of the fixture's synthetic ones or a placeholder.
  local named
  named=$(grep -oE 'features/[A-Za-z0-9{}<>_-]+' "$REF" | sort -u | grep -vxE 'features/(\{feature\}|event-reminders|calendar-sharing)' || true)
  [ -z "$named" ] || { echo "unexpected features: $named" >&2; return 1; }
  # Its only links outside the skill are example URLs.
  refute_grep -qE 'https?://' <<< "$(grep -oE 'https?://[^ )]+' "$REF" | grep -v '^https://example\.com' || true)"
  grep -qF "tests/fixtures/modernization/" <<< "$text"
}

@test "SKILL.md links the modernization reference and routes 0.1.0 specs to it" {
  grep -qF '](references/modernization.md)' "$SCRIPT_DIR/SKILL.md"
  grep -qE '^\| Modernization \| [^|]*0\.1\.0[^|]* \| .* \| \[modernization\.md\]\(references/modernization\.md\) \|$' "$SCRIPT_DIR/SKILL.md"
  grep -q "modernize" <<< "$(sed -n '3p' "$SCRIPT_DIR/SKILL.md")"
}

@test "the OKF profile reference documents archived originals and points to the modernization guide" {
  local text
  text=$(joined "$SCRIPT_DIR/references/okf-profile.md")
  grep -qF '[modernization.md](modernization.md)' <<< "$text"
  refute_grep -q "is #46" <<< "$text"
  grep -q "archived original" <<< "$text"
  grep -qF 'changes/archive/YYYY-MM-DD-initial/' <<< "$text"
  # The archived originals are identified explicitly, not by location alone.
  grep -qF 'only `PRD.md` and `TRD.md`' <<< "$text"
  grep -qF 'no `deltas/`' <<< "$text"
  grep -qF 'Modernized entry' <<< "$text"
  # The checks for a conversion in progress, with the 0.1.0 folders pending.
  grep -qF 'check --pending {unconverted} docs/product' <<< "$text"
  # Index generation takes the same scope, so it writes nothing in the
  # folders not yet converted.
  grep -qF 'index --pending {unconverted} docs/product' <<< "$text"
}

@test "one note covers the gates while modernization is in progress, and each gate links it next to its check" {
  local refs="$SCRIPT_DIR/references" note
  note=$(awk '/^## / { on = ($0 == "## While modernization is in progress") } on' "$refs/open-questions.md" | tr -s '\n ' '  ')
  [ -n "$note" ]
  grep -qF 'blocking --pending {unconverted} docs/product {feature}/{change}' <<< "$note"
  grep -q "one \`--pending\` for every feature folder still in the 0.1.0 layout" <<< "$note"
  grep -q "Every converted folder is still validated" <<< "$note"
  grep -q "the maintainer reads the original question tables in each pending folder" <<< "$note"
  grep -q "missing from the generated index" <<< "$note"
  grep -q "Before accepting a pass" <<< "$note"
  # It has one home; the others link it.
  refute_grep -rq "^#* While modernization is in progress" "$refs" --exclude=open-questions.md
  refute_grep -q "^#* While modernization is in progress" "$SCRIPT_DIR/SKILL.md"
  local link='open-questions.md#while-modernization-is-in-progress' section
  grep -qF "]($link)" "$REF"
  # Ratification: the design-level check, step 3.
  section=$(awk '/^[0-9]+\. / { on = /^3\. / } on' "$refs/ratification.md")
  grep -qF 'open-questions.py" blocking' <<< "$section"
  grep -qF "]($link)" <<< "$section"
  # The handoff: when it is sent, and the release check.
  for heading in "## When it is sent" "## The ship signal and the release check"; do
    section=$(awk -v h="$heading" '/^## / { on = ($0 == h) } on' "$refs/implementation-handoff.md")
    grep -qF 'open-questions.py" blocking' <<< "$section" || { echo "$heading: no check" >&2; return 1; }
    grep -qF "]($link)" <<< "$section" || { echo "$heading: no link" >&2; return 1; }
  done
  # SKILL.md's release check.
  section=$(grep '^| Release Check |' "$SCRIPT_DIR/SKILL.md")
  grep -qF 'open-questions.py" blocking' <<< "$section"
  grep -qF "](references/$link)" <<< "$section"
}

@test "docs/development.md runs this suite" {
  grep -qF 'nix develop -c bats plugins/product-development/skills/product-development/tests/modernization.bats' "$REPO_ROOT/docs/development.md"
}

# --- Archived originals in the profile checks ---

@test "profile: the original PRD and TRD in a modernized -initial archive are skipped and indexed as archived originals" {
  small_bundle
  modernized_archive
  run python3 "$PROFILE" index "$BUNDLE"
  [ "$status" -eq 0 ]
  run python3 "$PROFILE" check "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  local index="$BUNDLE/features/demo/changes/archive/2026-04-20-initial/index.md"
  grep -qx "# Other files" "$index"
  grep -qx "\* \[PRD.md\](PRD.md) - Archived original, kept byte for byte without front matter." "$index"
  grep -qx "\* \[TRD.md\](TRD.md) - Archived original, kept byte for byte without front matter." "$index"
  refute_grep -qx "# Documents" "$index"
}

@test "profile: any other file with no front matter in a modernized -initial archive still fails" {
  small_bundle
  modernized_archive
  local archive="features/demo/changes/archive/2026-04-20-initial"
  printf '# Notes\n' > "$BUNDLE/$archive/notes.md"
  python3 "$PROFILE" index "$BUNDLE" >/dev/null
  run python3 "$PROFILE" check "$BUNDLE"
  echo "$output"
  [ "$status" -eq 1 ]
  grep -qF "$archive/notes.md: no type" <<< "$output"
  refute_grep -qF "$archive/PRD.md" <<< "$output"
  # Only the PRD and TRD are labeled archived originals.
  [ "$(grep -c "Archived original" "$BUNDLE/$archive/index.md")" -eq 2 ]
  refute_grep -qF "[notes.md](notes.md) - Archived original" "$BUNDLE/$archive/index.md"
}

@test "profile: a PRD with no front matter in an -initial archive that modernization did not make still fails" {
  local archive="features/demo/changes/archive/2026-04-20-initial" variant
  local delta='---\ntype: delta\ntitle: Demo delta\ndescription: A delta.\nstatus: deprecated\n---\n\n# Delta: demo.md\n'
  for variant in canonized no-entry other-archive deltas; do
    small_bundle
    modernized_archive
    case "$variant" in
      # A change named `initial`, canonized as usual: deltas/ and a
      # Canonized entry, no Modernized entry.
      canonized)
        mkdir -p "$BUNDLE/$archive/deltas"
        printf -- "$delta" > "$BUNDLE/$archive/deltas/demo.delta.md"
        printf '# Feature log: demo\n\n## 2026-04-20\n\n- **Canonized:** initial\n  - Archive: [2026-04-20-initial](changes/archive/2026-04-20-initial/)\n' > "$BUNDLE/features/demo/log.md" ;;
      # The feature log has no Modernized entry.
      no-entry)
        printf '# Feature log: demo\n\n## 2026-04-20\n\n- **Shipped:** initial\n' > "$BUNDLE/features/demo/log.md" ;;
      # The Modernized entry links a different archive.
      other-archive)
        printf '# Feature log: demo\n\n## 2026-12-02\n\n- **Modernized:** demo\n  - Archive: [2026-03-01-initial](changes/archive/2026-03-01-initial/)\n' > "$BUNDLE/features/demo/log.md" ;;
      # The Modernized entry links this archive, but it holds deltas/.
      deltas)
        mkdir -p "$BUNDLE/$archive/deltas"
        printf -- "$delta" > "$BUNDLE/$archive/deltas/demo.delta.md" ;;
    esac
    python3 "$PROFILE" index "$BUNDLE" >/dev/null
    run python3 "$PROFILE" check "$BUNDLE"
    [ "$status" -eq 1 ] || { echo "$variant: $output" >&2; return 1; }
    grep -qF "$archive/PRD.md: no type" <<< "$output" || { echo "$variant: $output" >&2; return 1; }
    refute_grep -qF "Archived original" "$BUNDLE/$archive/index.md" || { echo "$variant: labeled an archived original" >&2; return 1; }
    rm -rf "$BUNDLE"
  done
}

@test "profile: a file with no front matter anywhere else still fails" {
  local dir
  for dir in \
      "features/demo" \
      "features/demo/changes/archive/2026-04-20-reminders" \
      "features/demo/changes/archive/initial" \
      "features/demo/changes/archive/2026-04-20-initial/deltas" \
      "features/demo/changes/2026-04-20-initial" \
      "shaping/demo--2026-04-20-initial"; do
    small_bundle
    mkdir -p "$BUNDLE/$dir"
    printf '# Untyped\n' > "$BUNDLE/$dir/notes.md"
    python3 "$PROFILE" index "$BUNDLE" >/dev/null
    run python3 "$PROFILE" check "$BUNDLE"
    [ "$status" -eq 1 ] || { echo "$dir: $output" >&2; return 1; }
    grep -qF "$dir/notes.md: no type" <<< "$output" || { echo "$dir: $output" >&2; return 1; }
    rm -rf "$BUNDLE"
  done
}

@test "profile: a file with front matter in a -initial archive is checked as usual" {
  small_bundle
  local dir="$BUNDLE/features/demo/changes/archive/2026-04-20-initial"
  mkdir -p "$dir"
  printf -- '---\ntype: prd\ntitle: Demo PRD\ndescription: A PRD.\nstatus: stable\n---\n\n# Demo PRD\n' > "$dir/PRD.md"
  printf -- '---\ntitle: Notes\n---\n\n# Notes\n' > "$dir/notes.md"
  python3 "$PROFILE" index "$BUNDLE" >/dev/null
  run python3 "$PROFILE" check "$BUNDLE"
  echo "$output"
  [ "$status" -eq 1 ]
  grep -qF "2026-04-20-initial/PRD.md: status 'stable' does not match the path, which gives 'deprecated'" <<< "$output"
  grep -qF "2026-04-20-initial/notes.md: no type" <<< "$output"
}

@test "profile: check --pending skips only the named 0.1.0 folders and checks everything else" {
  small_bundle
  mkdir -p "$BUNDLE/features/legacy/stories"
  printf '# Legacy PRD\n\n**Status:** Implemented\n' > "$BUNDLE/features/legacy/PRD.md"
  printf '# US-001: Legacy story\n' > "$BUNDLE/features/legacy/stories/US-001-legacy.md"
  python3 "$PROFILE" index "$BUNDLE" >/dev/null
  run python3 "$PROFILE" check "$BUNDLE"
  [ "$status" -eq 1 ]
  grep -qF "features/legacy/PRD.md: no type" <<< "$output"
  run python3 "$PROFILE" check --pending legacy "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"profile checks passed: 1 documents"* ]]
  grep -qF "skipped, pending modernization: features/legacy/" <<< "$output"
  # A stale index in a skipped feature is skipped too; one in scope fails.
  printf 'stale\n' >> "$BUNDLE/features/legacy/index.md"
  run python3 "$PROFILE" check --pending legacy "$BUNDLE"
  [ "$status" -eq 0 ]
  printf 'stale\n' >> "$BUNDLE/features/index.md"
  run python3 "$PROFILE" check --pending legacy "$BUNDLE"
  [ "$status" -eq 1 ]
  grep -qx "features/index.md: stale; run okf-profile.py index" <<< "$output"
  # Files outside features/ and in the converted feature are still checked.
  mkdir -p "$BUNDLE/research"
  printf '# Note\n' > "$BUNDLE/research/note.md"
  printf '# Untyped\n' > "$BUNDLE/features/demo/notes.md"
  python3 "$PROFILE" index "$BUNDLE" >/dev/null
  run python3 "$PROFILE" check --pending legacy "$BUNDLE"
  echo "$output"
  [ "$status" -eq 1 ]
  grep -qF "research/note.md: no type" <<< "$output"
  grep -qF "features/demo/notes.md: no type" <<< "$output"
  refute_grep -qF "features/legacy/" <<< "$(grep -v '^skipped' <<< "$output")"
}

@test "profile: --pending refuses a feature directory that does not exist" {
  small_bundle
  python3 "$PROFILE" index "$BUNDLE" >/dev/null
  run python3 "$PROFILE" check --pending missing "$BUNDLE"
  [ "$status" -eq 2 ]
  grep -qF "features/missing" <<< "$output"
  run python3 "$PROFILE" index --pending missing "$BUNDLE"
  [ "$status" -eq 2 ]
  grep -qF "features/missing" <<< "$output"
}

@test "profile: index --pending writes no index in a pending folder, and index --check --pending checks every other one" {
  small_bundle
  mkdir -p "$BUNDLE/features/legacy/stories" "$BUNDLE/research"
  printf '# Legacy PRD\n\n**Status:** Implemented\n' > "$BUNDLE/features/legacy/PRD.md"
  printf '# US-001: Legacy story\n' > "$BUNDLE/features/legacy/stories/US-001-legacy.md"
  run python3 "$PROFILE" index --pending legacy "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  # The converted feature, the files directly in features/ and everything
  # outside features/ get their indexes; the skipped folder gets none.
  [ -f "$BUNDLE/index.md" ]
  [ -f "$BUNDLE/features/index.md" ]
  [ -f "$BUNDLE/features/demo/index.md" ]
  [ -f "$BUNDLE/research/index.md" ]
  [ ! -e "$BUNDLE/features/legacy/index.md" ]
  [ ! -e "$BUNDLE/features/legacy/stories/index.md" ]
  grep -qF "* [legacy/](legacy/)" "$BUNDLE/features/index.md"
  run python3 "$PROFILE" index --check --pending legacy "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  run python3 "$PROFILE" index --check "$BUNDLE"
  [ "$status" -eq 1 ]
  grep -qx "features/legacy/index.md: missing; run okf-profile.py index" <<< "$output"
  run python3 "$PROFILE" check --pending legacy "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
}

@test "open-questions: --pending skips the question tables of the folders not yet converted" {
  grep -qF '| ID | Question | Owner |' "$OTHER_OLD/PRD.md"
  indexed_bundle
  local register="$BUNDLE/open-questions.md"
  # Unscoped, both commands refuse the 0.1.0 table, and index writes nothing.
  run python3 "$OPEN_QUESTIONS" check "$BUNDLE"
  [ "$status" -eq 1 ]
  grep -qF "features/calendar-sharing/PRD.md:" <<< "$output"
  run python3 "$OPEN_QUESTIONS" index "$BUNDLE"
  [ "$status" -eq 1 ]
  grep -qF "features/calendar-sharing/PRD.md:" <<< "$output"
  cmp "$BUNDLE_EXPECTED/open-questions.md" "$register"
  # Scoped to the conversion, both pass, and the index is unchanged.
  run python3 "$OPEN_QUESTIONS" index --pending calendar-sharing "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  cmp "$BUNDLE_EXPECTED/open-questions.md" "$register"
  run python3 "$OPEN_QUESTIONS" check --pending calendar-sharing "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  diff -r "$OTHER_OLD" "$BUNDLE/features/calendar-sharing"
}

@test "open-questions: a valid row in a pending folder counts: it is indexed and holds the converted change it names" {
  indexed_bundle
  local prd="$BUNDLE/features/calendar-sharing/PRD.md"
  cat >> "$prd" <<'EOF'

## Questions for the conversion

| ID | Question | Blocking level | Blocks | Resolution | Deferred to | Approval |
|----|----------|----------------|--------|------------|-------------|----------|
| <a name="oq-2"></a>OQ-2 | Do SMS reminders reach the members a calendar is shared with? | design | event-reminders/sms-reminders | maintainer decision | — | — |
EOF
  run python3 "$OPEN_QUESTIONS" blocking --pending calendar-sharing "$BUNDLE" event-reminders/sms-reminders --level design
  echo "$output"
  [ "$status" -eq 1 ]
  grep -qF "features/calendar-sharing/PRD.md#oq-2  design" <<< "$output"
  # The row still in the 0.1.0 format is skipped: no command sees it.
  refute_grep -qF "features/calendar-sharing/PRD.md#oq-1" <<< "$output"
  run python3 "$OPEN_QUESTIONS" index --pending calendar-sharing "$BUNDLE"
  [ "$status" -eq 0 ]
  grep -qF "[features/calendar-sharing/PRD.md#oq-2]" "$BUNDLE/open-questions.md"
  refute_grep -qF "[features/calendar-sharing/PRD.md#oq-1]" "$BUNDLE/open-questions.md"
}

@test "the pending contract says valid rows count and 0.1.0 rows are read by hand, in one voice" {
  local note mod skill
  note=$(awk '/^## / { on = ($0 == "## While modernization is in progress") } on' "$SCRIPT_DIR/references/open-questions.md" | tr -s '\n ' '  ')
  mod=$(joined "$SCRIPT_DIR/references/modernization.md")
  skill=$(joined "$SCRIPT_DIR/SKILL.md")
  grep -q "A valid row in a pending folder counts: it is indexed, and \`blocking\` sees it" <<< "$note"
  grep -q "Rows in a table still in the 0.1.0 format are skipped" <<< "$note"
  refute_grep -q "invisible to \`blocking\`" <<< "$note"
  grep -q "a valid row there counts, indexed and seen by \`blocking\`" <<< "$mod"
  grep -q "the rows of tables still in the 0.1.0 format" <<< "$skill"
}

@test "open-questions: a feature converted earlier stays validated and indexed while another is pending" {
  indexed_bundle
  convert_other
  cat >> "$BUNDLE/features/calendar-sharing/calendar-sharing-spec.md" <<'EOF'

## Open Questions

| ID | Question | Blocking level | Blocks | Resolution | Deferred to | Approval |
|----|----------|----------------|--------|------------|-------------|----------|
| <a name="oq-1"></a>OQ-1 | Can the owner share a calendar with a person who has no account yet? | none yet | this document | maintainer decision | — | — |
EOF
  run python3 "$OPEN_QUESTIONS" index "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  local row='features/calendar-sharing/calendar-sharing-spec.md#oq-1'
  grep -qF "$row" "$BUNDLE/open-questions.md"
  cp "$BUNDLE/open-questions.md" "$WORK/register"
  # A third folder still in the 0.1.0 layout, with its own question table.
  mkdir -p "$BUNDLE/features/task-lists"
  cp "$OTHER_OLD/PRD.md" "$BUNDLE/features/task-lists/PRD.md"
  run python3 "$OPEN_QUESTIONS" check "$BUNDLE"
  [ "$status" -eq 1 ]
  grep -qF "features/task-lists/PRD.md:" <<< "$output"
  # With task-lists pending, calendar-sharing's question stays indexed.
  run python3 "$OPEN_QUESTIONS" check --pending task-lists "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  run python3 "$OPEN_QUESTIONS" index --pending task-lists "$BUNDLE"
  [ "$status" -eq 0 ]
  cmp "$WORK/register" "$BUNDLE/open-questions.md"
}

@test "open-questions: --pending still checks question links between the pending folders and the rest" {
  indexed_bundle
  local spec="$BUNDLE/features/event-reminders/reminders.md"
  local trd="$BUNDLE/features/calendar-sharing/TRD.md"
  cp "$spec" "$WORK/spec"
  cp "$trd" "$WORK/trd"
  # A live document's link into a skipped folder must resolve.
  printf '\nSee [sharing OQ-9](../calendar-sharing/PRD.md#oq-9).\n' >> "$spec"
  run python3 "$OPEN_QUESTIONS" check --pending calendar-sharing "$BUNDLE"
  echo "$output"
  [ "$status" -eq 1 ]
  grep -qF "features/event-reminders/reminders.md:" <<< "$output"
  grep -qF "link ../calendar-sharing/PRD.md#oq-9 does not resolve" <<< "$output"
  sed -i.bak 's|PRD.md#oq-9|PRD.md#oq-1|' "$spec"
  run python3 "$OPEN_QUESTIONS" check --pending calendar-sharing "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  cp "$WORK/spec" "$spec"
  # A skipped folder's link into the scope must resolve too.
  printf '\nSee [reminders OQ-3](../event-reminders/reminders.md#oq-3).\n' >> "$trd"
  run python3 "$OPEN_QUESTIONS" check --pending calendar-sharing "$BUNDLE"
  echo "$output"
  [ "$status" -eq 1 ]
  grep -qF "features/calendar-sharing/TRD.md:" <<< "$output"
  grep -qF "link ../event-reminders/reminders.md#oq-3 does not resolve" <<< "$output"
  # Its links within the skipped folders wait for its own conversion.
  cp "$WORK/trd" "$trd"
  printf '\nSee [PRD OQ-7](PRD.md#oq-7).\n' >> "$trd"
  run python3 "$OPEN_QUESTIONS" check --pending calendar-sharing "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
}

@test "open-questions: links inside the archived originals never fail a check; a live link into the archive does" {
  indexed_bundle
  local archive="$BUNDLE/features/event-reminders/changes/archive/2026-04-20-initial"
  # A link that resolved from the feature folder breaks once the TRD is
  # archived three levels down. The original stays as it is, and the check
  # passes.
  printf '\nSee [sharing OQ-1](../calendar-sharing/PRD.md#oq-1).\n' >> "$archive/TRD.md"
  run python3 "$OPEN_QUESTIONS" check --pending calendar-sharing "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  # Only the originals are exempt, identified as the profile identifies
  # them: once the archive holds deltas/, the link is checked.
  mkdir "$archive/deltas"
  run python3 "$OPEN_QUESTIONS" check --pending calendar-sharing "$BUNDLE"
  echo "$output"
  [ "$status" -eq 1 ]
  grep -qF "2026-04-20-initial/TRD.md:" <<< "$output"
  rmdir "$archive/deltas"
  # Any other file in the archive is checked as usual.
  printf '# Notes\n\nSee [sharing OQ-1](../calendar-sharing/PRD.md#oq-1).\n' > "$archive/notes.md"
  run python3 "$OPEN_QUESTIONS" check --pending calendar-sharing "$BUNDLE"
  echo "$output"
  [ "$status" -eq 1 ]
  grep -qF "2026-04-20-initial/notes.md:" <<< "$output"
  refute_grep -qF "2026-04-20-initial/TRD.md:" <<< "$output"
  rm "$archive/notes.md"
  # A live document's broken link into the archive fails.
  printf '\nSee [original OQ-9](changes/archive/2026-04-20-initial/PRD.md#oq-9).\n' >> "$BUNDLE/features/event-reminders/reminders.md"
  run python3 "$OPEN_QUESTIONS" check --pending calendar-sharing "$BUNDLE"
  echo "$output"
  [ "$status" -eq 1 ]
  grep -qF "link changes/archive/2026-04-20-initial/PRD.md#oq-9 does not resolve" <<< "$output"
}

@test "open-questions: --pending refuses a feature directory that does not exist" {
  indexed_bundle
  run python3 "$OPEN_QUESTIONS" check --pending missing "$BUNDLE"
  [ "$status" -eq 2 ]
  grep -qF "features/missing" <<< "$output"
}

@test "open-questions: --pending never hides a converted feature's broken table from blocking, check or index" {
  # event-reminders is being converted, calendar-sharing is pending, and
  # event-invitations was converted earlier.
  indexed_bundle
  converted_earlier
  local spec="$CONVERTED/event-invitations-spec.md" register="$BUNDLE/open-questions.md"
  run python3 "$OPEN_QUESTIONS" index --pending calendar-sharing "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  grep -qF "features/event-invitations/event-invitations-spec.md#oq-1" "$register"
  cp "$register" "$WORK/register"
  run python3 "$OPEN_QUESTIONS" blocking --pending calendar-sharing "$BUNDLE" event-reminders/invitee-reminders --level design
  echo "$output"
  [ "$status" -eq 1 ]
  grep -qF "features/event-invitations/event-invitations-spec.md#oq-1  design" <<< "$output"
  # A typo in the converted feature's table header makes its table unreadable:
  # every command reports it instead of passing without the question.
  sed -i.bak 's/| Blocking level |/| Blocking Level |/' "$spec"
  rm "$spec.bak"
  local command
  for command in "blocking --pending calendar-sharing $BUNDLE event-reminders/invitee-reminders --level design" \
                 "check --pending calendar-sharing $BUNDLE" \
                 "index --pending calendar-sharing $BUNDLE"; do
    # shellcheck disable=SC2086
    run python3 "$OPEN_QUESTIONS" $command
    echo "$command: $output"
    [ "$status" -eq 1 ]
    grep -qF "features/event-invitations/event-invitations-spec.md:" <<< "$output"
    grep -qF "open-questions table must have exactly the columns" <<< "$output"
    # The pending folder's 0.1.0 table is still not reported.
    refute_grep -qF "features/calendar-sharing/" <<< "$output"
  done
  cmp "$WORK/register" "$register"
}

@test "profile: --pending never hides a converted feature's problems from check or index --check" {
  indexed_bundle
  converted_earlier
  run python3 "$PROFILE" index --pending calendar-sharing "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  grep -qx "skipped, pending modernization: features/calendar-sharing/" <<< "$output"
  run python3 "$PROFILE" check --pending calendar-sharing "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  # The converted feature's overview loses its type, and its index goes stale.
  sed -i.bak '/^type: feature-spec-overview$/d' "$CONVERTED/event-invitations-spec.md"
  rm "$CONVERTED/event-invitations-spec.md.bak"
  printf 'stale\n' >> "$CONVERTED/index.md"
  run python3 "$PROFILE" check --pending calendar-sharing "$BUNDLE"
  echo "$output"
  [ "$status" -eq 1 ]
  grep -qF "features/event-invitations/event-invitations-spec.md: no type" <<< "$output"
  grep -qx "features/event-invitations/index.md: stale; run okf-profile.py index" <<< "$output"
  refute_grep -qF "features/calendar-sharing/" <<< "$(grep -v '^skipped' <<< "$output")"
  run python3 "$PROFILE" index --check --pending calendar-sharing "$BUNDLE"
  echo "$output"
  [ "$status" -eq 1 ]
  grep -qx "features/event-invitations/index.md: stale; run okf-profile.py index" <<< "$output"
  refute_grep -qF "features/calendar-sharing/" <<< "$output"
}

@test "--pending refuses a folder that is not in the 0.1.0 layout" {
  indexed_bundle
  converted_earlier
  local script folder
  for script in "$PROFILE" "$OPEN_QUESTIONS"; do
    # A converted feature: it has a feature spec overview.
    for folder in event-invitations event-reminders; do
      run python3 "$script" check --pending calendar-sharing --pending "$folder" "$BUNDLE"
      echo "$output"
      [ "$status" -eq 2 ]
      grep -qF "features/$folder/$folder-spec.md" <<< "$output"
      run python3 "$script" index --pending "$folder" "$BUNDLE"
      [ "$status" -eq 2 ]
    done
  done
  run python3 "$OPEN_QUESTIONS" blocking --pending event-invitations "$BUNDLE" event-reminders/invitee-reminders --level design
  [ "$status" -eq 2 ]
  # A PRD with OKF front matter.
  mkdir -p "$BUNDLE/features/task-lists"
  printf -- '---\ntype: prd\nstatus: draft\n---\n\n# Task lists\n' > "$BUNDLE/features/task-lists/PRD.md"
  for script in "$PROFILE" "$OPEN_QUESTIONS"; do
    run python3 "$script" check --pending task-lists "$BUNDLE"
    echo "$output"
    [ "$status" -eq 2 ]
    grep -qF "features/task-lists/PRD.md has front matter" <<< "$output"
  done
  # A folder with no 0.1.0 PRD at all.
  rm "$BUNDLE/features/task-lists/PRD.md"
  for script in "$PROFILE" "$OPEN_QUESTIONS"; do
    run python3 "$script" check --pending task-lists "$BUNDLE"
    echo "$output"
    [ "$status" -eq 2 ]
    grep -qF "features/task-lists has no PRD.md" <<< "$output"
  done
}

# --- The fixture: the 0.1.0 start state ---

@test "fixture start: the 0.1.0 folder has a changelog table, a status field and a committed plan" {
  local doc
  for doc in "$OLD/PRD.md" "$OLD/TRD.md"; do
    [ "$(head -1 "$doc")" != "---" ]
    grep -qx "\*\*Status:\*\* Implemented" "$doc"
    grep -qx "## Changelog" "$doc"
    grep -qx "| Date | Change | Rationale |" "$doc"
  done
  ls "$START"/docs/plans/*.md >/dev/null
  grep -q "^# .*Implementation Plan" "$START"/docs/plans/*.md
}

@test "fixture start: one requirement never shipped, one disagrees with the code, one market detail" {
  local code="$START/src/reminders/schedule.ts"
  # FR-4 asks for SMS; the code ships push only.
  grep -q "^| FR-4 | .*SMS" "$OLD/PRD.md"
  grep -qx 'export const CHANNELS = \["push"\] as const;' "$code"
  # FR-2 says 30 minutes; the code says 10.
  grep -q "^| FR-2 | The reminder arrives 30 minutes before" "$OLD/PRD.md"
  grep -qx "export const REMINDER_LEAD_MINUTES = 10;" "$code"
  # A market detail in the Problem section.
  grep -q "Competing shared-calendar apps remind only the person who created the event" "$OLD/PRD.md"
}

@test "fixture start: 0.1.0 installed AGENTS.md and README.md, with its instructions and the project's own guidance" {
  local docs="$START/docs/product"
  grep -qF 'Create `docs/product/features/{feature}/PRD.md`.' "$docs/AGENTS.md"
  grep -q "update in place and append to the changelog" "$docs/AGENTS.md"
  grep -qF '`features/{feature}/PRD.md` — product requirements' "$docs/README.md"
  grep -qx "## Project conventions" "$docs/AGENTS.md"
  grep -qx "## Project notes" "$docs/README.md"
}

@test "fixture start: a live open question in the PRD, linked from the story and the TRD" {
  grep -qF '| <a name="oq-1"></a>OQ-1 | Does a member have to agree to SMS reminders' "$OLD/PRD.md"
  grep -qF '[OQ-1](../PRD.md#oq-1)' "$OLD/stories/US-001-get-reminded.md"
  grep -qF '[PRD OQ-1](PRD.md#oq-1)' "$OLD/TRD.md"
}

# --- The fixture: the converted result ---

@test "converted: the original PRD and TRD sit in the archive, byte-identical and without front matter" {
  local doc
  for doc in PRD.md TRD.md; do
    cmp "$OLD/$doc" "$ARCHIVE/$doc"
    [ "$(head -1 "$ARCHIVE/$doc")" != "---" ]
  done
  # Named for the original documents' date, holding only the originals.
  grep -qx "\*\*Created:\*\* 2026-04-20" "$OLD/PRD.md"
  [ "$(ls "$ARCHIVE")" = "$(printf '%s\n' PRD.md TRD.md)" ]
  # The 0.1.0 folder keeps no PRD or TRD at the feature root.
  [ ! -e "$FEATURE/PRD.md" ] && [ ! -e "$FEATURE/TRD.md" ]
}

@test "converted: the feature spec covers only shipped behavior" {
  local spec=("$FEATURE/event-reminders-spec.md" "$FEATURE/reminders.md" "$FEATURE/stories" "$FEATURE/scenarios")
  # Units derived from the original PRD's shipped requirements, IDs kept.
  local units
  units=$(grep -oE '^### [A-Z]+-[0-9]+' "$FEATURE/reminders.md" "$FEATURE/event-reminders-spec.md" | sed 's/.*### //' | sort)
  [ "$units" = "$(printf '%s\n' FR-1 FR-2 FR-3)" ]
  local id
  for id in $units; do grep -q "^| $id | " "$OLD/PRD.md"; done
  # The requirement that never shipped is nowhere in the spec.
  refute_grep -rqi "sms\|FR-4" "${spec[@]}"
  # FR-2 states what the code does, as the maintainer ruled.
  local lead
  lead=$(sed -n 's/^export const REMINDER_LEAD_MINUTES = \([0-9]*\);$/\1/p' "$START/src/reminders/schedule.ts")
  grep -q "The reminder arrives $lead minutes before the event starts." "$FEATURE/reminders.md"
  refute_grep -rq "30 minutes" "${spec[@]}"
  # Durable tense: no change events in the spec.
  refute_grep -rqiwE "now|no longer|formerly|will" "$FEATURE/event-reminders-spec.md" "$FEATURE/reminders.md"
}

@test "fixture start: the story and the scenario file assert the documents' lead time and carry an unshipped criterion" {
  local story="$OLD/stories/US-001-get-reminded.md" scenario="$OLD/scenarios/event-reminders.feature"
  grep -qx -- "- \[x\] The reminder arrives 30 minutes before the event starts." "$story"
  grep -q -- "^- \[ \] Without the app installed, I get the reminder by SMS." "$story"
  grep -qx "    When it is 13:30" "$scenario"
  grep -q "Scenario: A member without the app is reminded by SMS" "$scenario"
}

@test "converted: stories and scenarios reach the feature root with the ruling applied and only what shipped" {
  local story="stories/US-001-get-reminded.md" scenario="scenarios/event-reminders.feature"
  grep -qx "type: story" "$FEATURE/$story"
  grep -qx "status: stable" "$FEATURE/$story"
  refute_grep -q "^\*\*Status:\*\*" "$FEATURE/$story"
  # The FR-2 ruling, the code is right, reaches the story and the scenario.
  grep -qx -- "- \[x\] The reminder arrives 10 minutes before the event starts." "$FEATURE/$story"
  grep -qx "    When it is 13:50" "$FEATURE/$scenario"
  refute_grep -q "30 minutes\|13:30" "$FEATURE/$story" "$FEATURE/$scenario"
  # The unshipped SMS criterion and scenario are split off.
  refute_grep -qi "sms" "$FEATURE/$story" "$FEATURE/$scenario"
  refute_grep -q "^- \[ \]" "$FEATURE/$story"
  # Apart from the ruling and the split, each keeps its text.
  [ "$(grep -v '^\*\*Status:\*\*' "$OLD/$story" | grep -v 'SMS' | sed 's/30 minutes/10 minutes/; s/, FR-4$//')" = "$(body "$FEATURE/$story")" ]
  [ "$(without_sms_scenarios "$OLD/$scenario" | sed 's/30 minutes/10 minutes/; s/13:30/13:50/')" = "$(cat "$FEATURE/$scenario")" ]
}

@test "converted: the change carries the split story and scenario file, listed in its delta as whole-file units" {
  local story="stories/US-001-get-reminded.md" scenario="scenarios/event-reminders.feature"
  grep -qx "type: story" "$SHAPING/$story"
  grep -qx "status: draft" "$SHAPING/$story"
  # The change's story is the shipped story plus the deferred criterion,
  # which now traces to FR-5.
  [ "$(diff <(body "$FEATURE/$story") <(body "$SHAPING/$story") | grep '^[<>]')" = "$(printf '%s\n' \
    '< **PRD Requirement:** FR-1, FR-2, FR-3' \
    '> **PRD Requirement:** FR-1, FR-2, FR-3, FR-5' \
    '> - [ ] Without the app installed, I get the reminder by SMS. Consent is open: [OQ-1](../sms-reminders.md#oq-1).')" ]
  # The change's scenario file is the shipped file plus the SMS scenario.
  [ "$(without_sms_scenarios "$SHAPING/$scenario")" = "$(cat "$FEATURE/$scenario")" ]
  grep -q "Scenario: A member without the app is reminded by SMS" "$SHAPING/$scenario"
  # Both are MODIFIED whole-file units; the base check compares their base
  # text with the feature root.
  local entries
  entries=$(delta_entries "$SHAPING/deltas/reminders.delta.md")
  grep -qxF "MODIFIED|$story|file" <<< "$entries"
  grep -qxF "MODIFIED|$scenario|file" <<< "$entries"
  run python3 "$DELTAS" base-check "$FEATURE" "$SHAPING"
  echo "$output"
  [ "$status" -eq 0 ]
}

@test "converted: the requirement that never shipped is a change in shaping/" {
  local doc="$SHAPING/sms-reminders.md" delta="$SHAPING/deltas/reminders.delta.md"
  grep -qx "type: shaping" "$doc"
  grep -qx "status: draft" "$doc"
  grep -qx "x-amends: event-reminders" "$doc"
  grep -qF '"A member without the app installed gets the reminder by SMS."' "$doc"
  grep -q "that approval does not carry over" <<< "$(joined "$doc")"
  grep -qx "type: delta" "$delta"
  grep -qx "status: draft" "$delta"
  # FR-4 stays in the archive as provenance; the delta adds the next free ID.
  check_sms_delta "$delta"
  refute_grep -q "FR-4" "$delta"
  run python3 "$DELTAS" base-check "$FEATURE" "$SHAPING"
  echo "$output"
  [ "$status" -eq 0 ]
  # Nothing is ratified: the feature holds no change but the archive.
  [ "$(ls "$FEATURE/changes")" = "archive" ]
  [ "$(ls "$FEATURE/changes/archive")" = "2026-04-20-initial" ]
}

@test "converted: the delta check fails when the delta does not add FR-5" {
  local delta="$WORK/reminders.delta.md"
  sed 's/^## ADDED$/## ADDITIONS/' "$SHAPING/deltas/reminders.delta.md" > "$delta"
  ! cmp -s "$delta" "$SHAPING/deltas/reminders.delta.md"
  # The heading and text are still there, but the parser yields no ADDED entry.
  grep -qx "### FR-5 SMS reminders" "$delta"
  run check_sms_delta "$delta"
  echo "$output"
  [ "$status" -eq 1 ]
  grep -qF "no ADDED FR-5 entry" <<< "$output"
}

@test "converted: the open question moved to the shaping document, inbound links rebased, and the open-questions check passes" {
  local doc="$SHAPING/sms-reminders.md"
  grep -qF '| <a name="oq-1"></a>OQ-1 | Does a member have to agree to SMS reminders before the first one is sent?' "$doc"
  grep -qF '| design | this change | research | — | — |' "$doc"
  # The inbound link from the story points at the question's new home.
  grep -qF '[OQ-1](../sms-reminders.md#oq-1)' "$SHAPING/stories/US-001-get-reminded.md"
  refute_grep -rqF '../PRD.md#oq-1' "$BUNDLE_EXPECTED/shaping" "$FEATURE/stories" "$FEATURE/scenarios"
  # The TRD's link to the PRD's question still resolves inside the archive.
  grep -qF '[PRD OQ-1](PRD.md#oq-1)' "$ARCHIVE/TRD.md"
  # The register's index lists the moved question.
  grep -qF 'shaping/event-reminders--sms-reminders/sms-reminders.md#oq-1' "$BUNDLE_EXPECTED/open-questions.md"
  indexed_bundle
  run python3 "$OPEN_QUESTIONS" check --pending calendar-sharing "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  # With the story's link left pointing at the PRD's old path, the check fails.
  sed -i.bak 's|(../sms-reminders.md#oq-1)|(../PRD.md#oq-1)|' "$BUNDLE/shaping/event-reminders--sms-reminders/stories/US-001-get-reminded.md"
  run python3 "$OPEN_QUESTIONS" check --pending calendar-sharing "$BUNDLE"
  echo "$output"
  [ "$status" -eq 1 ]
  grep -qF "stories/US-001-get-reminded.md:" <<< "$output"
  grep -qF "link ../PRD.md#oq-1 does not resolve" <<< "$output"
}

@test "converted: the market detail ends up in a research note" {
  grep -qx "type: research-note" "$RESEARCH"
  grep -qx "status: stable" "$RESEARCH"
  local text
  text=$(joined "$RESEARCH")
  grep -q "Competing shared-calendar apps remind only the person who created the event" <<< "$text"
  grep -q "31 said a member had missed a shared event" <<< "$text"
  # It left the documents that keep behavior and shaping.
  refute_grep -rqi "competing\|survey" "$FEATURE/event-reminders-spec.md" "$FEATURE/reminders.md" "$FEATURE/stories" "$SHAPING"
}

@test "converted: the log carries every changelog row" {
  local log="$FEATURE/log.md"
  [ "$( (changelog_rows "$OLD/PRD.md"; changelog_rows "$OLD/TRD.md") | wc -l)" -eq 4 ]
  check_log_rows "$log"
  # Dated headings, oldest first, one per day.
  local dates
  dates=$(sed -n 's/^## \([0-9-]*\)$/\1/p' "$log")
  [ "$dates" = "$(sort -u <<< "$dates")" ]
}

@test "converted: the log check fails when a changelog row's entry is missing or its document or rationale moves" {
  local log="$WORK/log.md"
  # The TRD's Initial version entry deleted: the PRD's has the same text.
  awk '/^- \*\*Recorded in 0\.1\.0:\*\* Initial version$/ { n++; if (n == 2) { skip = 1; next } }
       skip && /^  - / { next } { skip = 0; print }' "$FEATURE/log.md" > "$log"
  [ "$(grep -c "Initial version" "$log")" -eq 1 ]
  run check_log_rows "$log"
  echo "$output"
  [ "$status" -eq 1 ]
  grep -qF "missing entry: TRD 2026-04-20 Initial version" <<< "$output"
  # The two 2026-05-11 entries' reasons swapped: each is still in the day's
  # section, but no longer in its own entry.
  local a="  - Reason: Members who declined an event were still reminded, and some turned reminders off altogether."
  local b="  - Reason: Follows the PRD change that added FR-3."
  awk -v a="$a" -v b="$b" '$0 == a { print b; next } $0 == b { print a; next } { print }' "$FEATURE/log.md" > "$log"
  ! cmp -s "$log" "$FEATURE/log.md"
  [ "$(sort "$log")" = "$(sort "$FEATURE/log.md")" ]
  run check_log_rows "$log"
  echo "$output"
  [ "$status" -eq 1 ]
}

@test "converted: the log carries the mismatch ruling and the modernization" {
  local log="$FEATURE/log.md"
  local ruling
  ruling=$(sed -n '/^- \*\*Decision:\*\* FR-2 reminder lead time$/,/^- \*\*/p' "$log")
  grep -q "^  - Mismatch: The original PRD says the reminder arrives 30 minutes" <<< "$ruling"
  grep -q "^  - Ruling: The code is right." <<< "$ruling"
  grep -q "^  - Ruled by: the maintainer" <<< "$ruling"
  local entry
  entry=$(sed -n '/^- \*\*Modernized:\*\* event-reminders$/,$p' "$log")
  grep -qF "  - Archive: [2026-04-20-initial](changes/archive/2026-04-20-initial/)" <<< "$entry"
  grep -qF 'shaping/event-reminders--sms-reminders/' <<< "$entry"
  grep -qF 'research/2026-03-16-reminder-survey.md' <<< "$entry"
  grep -q "^  - Retired: .*The maintainer approved the retirement" <<< "$entry"
}

@test "converted: AGENTS.md and README.md follow the current templates and keep the project's own guidance" {
  local docs="$BUNDLE_EXPECTED" file
  # No 0.1.0 instruction is left active.
  refute_grep -qF 'features/{feature}/PRD.md' "$docs/AGENTS.md" "$docs/README.md"
  refute_grep -qi "update in place\|append to the changelog" "$docs/AGENTS.md" "$docs/README.md"
  # The project's own guidance is kept, as written.
  [ "$(sed -n '/^## Project conventions$/,$p' "$docs/AGENTS.md")" = "$(sed -n '/^## Project conventions$/,$p' "$START/docs/product/AGENTS.md")" ]
  [ "$(sed -n '/^## Project notes$/,$p' "$docs/README.md")" = "$(sed -n '/^## Project notes$/,$p' "$START/docs/product/README.md")" ]
  # Apart from it, each is the current template as init.sh renders it for
  # this repository, and the rest of the scaffold is in place.
  local repo="$WORK/repo"
  cp -R "$START" "$repo"
  rm "$repo/docs/product/AGENTS.md" "$repo/docs/product/README.md"
  run bash "$SCRIPT_DIR/scripts/init.sh" "$repo" --project-name "Shared Calendar" --surfaces mobile --non-interactive
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  [ "$(sed '/^## Project conventions$/,$d' "$docs/AGENTS.md")" = "$(cat "$repo/docs/product/AGENTS.md")" ]
  [ "$(sed '/^## Project notes$/,$d' "$docs/README.md")" = "$(cat "$repo/docs/product/README.md")" ]
  for file in features/AGENTS.md ideas/AGENTS.md shaping/AGENTS.md; do
    cmp "$repo/docs/product/$file" "$docs/$file"
  done
  grep -qx "type: open-questions" "$docs/open-questions.md"
}

@test "converted: no plan remains, and its durable content was kept first" {
  [ ! -e "$EXPECTED/docs/plans" ]
  refute_grep -rqi "implementation plan$" "$EXPECTED"
  refute_grep -rq "^## Task [0-9]" "$EXPECTED"
  # The plan's lead-time finding is the ruling's reason; its SMS note is in
  # the shaping document.
  grep -q "five of six testers had forgotten a reminder" "$FEATURE/log.md"
  grep -q "SMS provider contract was not signed" "$SHAPING/sms-reminders.md"
  # The code is unchanged.
  cmp "$START/src/reminders/schedule.ts" "$EXPECTED/src/reminders/schedule.ts"
}

@test "converted: every concept's OKF type and status match its path" {
  indexed_bundle
  run python3 "$PROFILE" check --pending calendar-sharing "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"profile checks passed: 13 documents"* ]]
  local row file type status
  for row in \
      "features/event-reminders/event-reminders-spec.md|feature-spec-overview|stable" \
      "features/event-reminders/reminders.md|feature-spec-facet|stable" \
      "features/event-reminders/stories/US-001-get-reminded.md|story|stable" \
      "shaping/event-reminders--sms-reminders/sms-reminders.md|shaping|draft" \
      "shaping/event-reminders--sms-reminders/deltas/reminders.delta.md|delta|draft" \
      "shaping/event-reminders--sms-reminders/stories/US-001-get-reminded.md|story|draft" \
      "research/2026-03-16-reminder-survey.md|research-note|stable" \
      "open-questions.md|open-questions|stable"; do
    IFS='|' read -r file type status <<< "$row"
    grep -qx "type: $type" "$BUNDLE/$file" || { echo "$file: type $type" >&2; return 1; }
    grep -qx "status: $status" "$BUNDLE/$file" || { echo "$file: status $status" >&2; return 1; }
  done
  # The archive's index lists the originals, which are not concepts.
  local index="$BUNDLE/features/event-reminders/changes/archive/2026-04-20-initial/index.md"
  grep -qF "* [PRD.md](PRD.md) - Archived original" "$index"
  grep -qF "* [TRD.md](TRD.md) - Archived original" "$index"
}

@test "converted: the second feature folder is untouched, and only it fails the whole-bundle check" {
  diff -r "$OTHER_OLD" "$OTHER"
  indexed_bundle
  finish_conversion
  # The finishing commands wrote nothing in the folder not yet converted.
  diff -r "$OTHER_OLD" "$BUNDLE/features/calendar-sharing"
  run python3 "$PROFILE" check "$BUNDLE"
  echo "$output"
  [ "$status" -eq 1 ]
  grep -qF "features/calendar-sharing/PRD.md: no type" <<< "$output"
  grep -qF "features/calendar-sharing/TRD.md: no type" <<< "$output"
  # Every problem is in the folder not yet converted.
  refute_grep -vE '^features/calendar-sharing/|^[0-9]+ profile problems' <<< "$output"
  # The unscoped open-questions check fails on its 0.1.0 question table, and
  # only on that.
  run python3 "$OPEN_QUESTIONS" check "$BUNDLE"
  echo "$output"
  [ "$status" -eq 1 ]
  grep -qF "features/calendar-sharing/PRD.md:" <<< "$output"
  grep -qF "open-questions table must have exactly the columns" <<< "$output"
  refute_grep -vE '^features/calendar-sharing/' <<< "$output"
}

@test "converted: after the last conversion, the whole-bundle profile check and the pinned validator pass" {
  # calendar-sharing has no Created header: its archive takes the date of
  # its changelog's initial row.
  refute_grep -q '^\*\*Created:\*\*' "$OTHER_OLD/PRD.md"
  local date
  date=$(changelog_rows "$OTHER_OLD/PRD.md" | awk -F'|' '$2 == "Initial version" { print $1 }')
  [ "$date" = "2026-03-02" ]
  indexed_bundle
  convert_other "$date"
  [ -f "$BUNDLE/features/calendar-sharing/changes/archive/2026-03-02-initial/PRD.md" ]
  cmp "$OTHER_OLD/PRD.md" "$BUNDLE/features/calendar-sharing/changes/archive/2026-03-02-initial/PRD.md"
  python3 "$PROFILE" index "$BUNDLE" >/dev/null
  run python3 "$PROFILE" check "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  run python3 "$VALIDATOR" "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"0 errors"* ]]
  # Its 0.1.0 question table is history now, in the archive.
  run python3 "$OPEN_QUESTIONS" check "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
}

@test "converted: the bundle conforms to OKF v0.3 under the pinned upstream validator" {
  indexed_bundle
  run python3 "$VALIDATOR" "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"0 errors"* ]]
}

# --- Other workflows while modernization is in progress ---

# Prints the open-questions and profile index and check commands in the
# fenced blocks of FILE between the lines matching START and END.
reference_commands() {
  sed -n "/$2/,/$3/p" "$1" |
    awk '/^ *```/ { fence = !fence; next } fence { sub(/^ +/, ""); print }' |
    grep -E '^python3 "<skill-dir>/scripts/(open-questions|okf-profile)\.py" (index|check) '
}

@test "fixture: the promotion and canonization index and check commands, as written, pass with a folder pending" {
  local commands command before after
  commands=$(reference_commands "$SCRIPT_DIR/references/ratification.md" '^5\. \*\*Indexes' '^6\. \*\*Promotion review')
  commands+=$'\n'$(reference_commands "$SCRIPT_DIR/references/canonization.md" '^### 4\. Archive the change' '^### 5\. ')
  [ "$(grep -c . <<< "$commands")" -eq 6 ] || { echo "$commands" >&2; return 1; }
  mkdir -p "$WORK/docs"
  cp -R "$BUNDLE_EXPECTED" "$WORK/docs/product"
  before=$(cd "$WORK/docs/product/features/calendar-sharing" && find . -type f -exec shasum {} + | sort)
  while IFS= read -r command; do
    command=${command//"<skill-dir>"/$SCRIPT_DIR}
    command=${command//"{unconverted}"/calendar-sharing}
    run bash -c 'cd "$1" && eval "$2"' _ "$WORK" "$command"
    [ "$status" -eq 0 ] || { echo "$command: $output" >&2; return 1; }
  done <<< "$commands"
  # Nothing was written into the folder not yet converted.
  after=$(cd "$WORK/docs/product/features/calendar-sharing" && find . -type f -exec shasum {} + | sort)
  [ "$before" = "$after" ]
  [ -f "$WORK/docs/product/features/event-reminders/index.md" ]
}

@test "every workflow that runs an open-questions or profile command links the shared note on pending folders" {
  local file
  for file in SKILL.md references/ratification.md references/canonization.md references/open-question-triage.md \
      references/product-vision.md references/implementation-handoff.md references/okf-profile.md references/initialization.md; do
    grep -qF 'open-questions.md#while-modernization-is-in-progress' "$SCRIPT_DIR/$file" \
      || { echo "$file: no link to the shared note" >&2; return 1; }
  done
}
