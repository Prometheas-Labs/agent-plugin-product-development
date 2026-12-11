#!/usr/bin/env bats

# Runs both scripts' --pending and archived-original rules on the modernization
# fixture: a 0.1.0 bundle, and the same bundle with one feature converted.

# The suite imports tests/helpers/deltas.py; never leave a bytecode cache
# beside it.
export PYTHONDONTWRITEBYTECODE=1

SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
PROFILE="$SCRIPT_DIR/scripts/okf-profile.py"
OPEN_QUESTIONS="$SCRIPT_DIR/scripts/open-questions.py"
VALIDATOR="$SCRIPT_DIR/tests/vendor/okf/validate.py"
DELTAS="$SCRIPT_DIR/tests/helpers/deltas.py"
FIXTURE="$SCRIPT_DIR/tests/fixtures/modernization"
BUNDLE_EXPECTED="$FIXTURE/expected/docs/product"
FEATURE="$BUNDLE_EXPECTED/features/event-reminders"
SHAPING="$BUNDLE_EXPECTED/shaping/event-reminders--sms-reminders"
# A second 0.1.0 feature folder, not yet converted.
OTHER_OLD="$FIXTURE/start/docs/product/features/calendar-sharing"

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
  local feature="$BUNDLE/features/calendar-sharing" date="2026-03-02"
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

# --- The fixture: the converted result ---

@test "converted: the delta lists the split story and scenario as whole-file units whose base text matches" {
  local story="stories/US-001-get-reminded.md" scenario="scenarios/event-reminders.feature"
  local entries
  entries=$(delta_entries "$SHAPING/deltas/reminders.delta.md")
  grep -qxF "MODIFIED|$story|file" <<< "$entries"
  grep -qxF "MODIFIED|$scenario|file" <<< "$entries"
  run python3 "$DELTAS" base-check "$FEATURE" "$SHAPING"
  echo "$output"
  [ "$status" -eq 0 ]
}

@test "converted: the delta adds the requirement that never shipped" {
  [ "$(delta_field "$SHAPING/deltas/reminders.delta.md" ADDED FR-5 Section)" = "Requirements" ]
}

@test "converted: the open-questions check passes, and fails on an inbound link left at the question's old path" {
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

@test "converted: the profile check counts the concepts and lists the archived originals" {
  indexed_bundle
  run python3 "$PROFILE" check --pending calendar-sharing "$BUNDLE"
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"profile checks passed: 13 documents"* ]]
  # The archive's index lists the originals, which are not concepts.
  local index="$BUNDLE/features/event-reminders/changes/archive/2026-04-20-initial/index.md"
  grep -qF "* [PRD.md](PRD.md) - Archived original" "$index"
  grep -qF "* [TRD.md](TRD.md) - Archived original" "$index"
}

@test "converted: the second feature folder is untouched, and only it fails the whole-bundle check" {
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
  indexed_bundle
  convert_other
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

# --- Documented commands ---

@test "the references' index and check commands pass as written with a folder pending" {
  local file commands command ran=0
  for file in "$SCRIPT_DIR"/references/*.md; do
    commands=$(grep -E '^ *python3 "<skill-dir>/scripts/(open-questions|okf-profile)\.py" (index|check) --pending \{unconverted\}' "$file") || continue
    rm -rf "$WORK/docs" && mkdir "$WORK/docs"
    cp -R "$BUNDLE_EXPECTED" "$WORK/docs/product"
    while IFS= read -r command; do
      command=${command//"<skill-dir>"/$SCRIPT_DIR}
      command=${command//"{unconverted}"/calendar-sharing}
      run bash -c 'cd "$1" && eval "$2"' _ "$WORK" "$command"
      [ "$status" -eq 0 ] || { echo "$file: $command: $output" >&2; return 1; }
      ran=$((ran + 1))
    done <<< "$commands"
    # Nothing was written into the folder not yet converted.
    diff -r "$OTHER_OLD" "$WORK/docs/product/features/calendar-sharing"
  done
  [ "$ran" -gt 0 ]
}
