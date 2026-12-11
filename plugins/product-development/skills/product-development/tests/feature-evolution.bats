#!/usr/bin/env bats

# Tests for tests/helpers/deltas.py: the overlap and base checks, and
# canonization of feature bundles, merges, splits and first versions.

SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"

# Fails unless grep runs and finds no match. A bare `! grep` mid-test never
# fails a bats test, and a missing file must not pass as "no match".
refute_grep() {
  local rc=0
  grep "$@" >/dev/null || rc=$?
  [ "$rc" -eq 1 ] || { echo "refute_grep $* exited $rc" >&2; return 1; }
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

# Fails unless FILE holds UNIT's New text from DELTA, as the delta helper
# parses it: assert_new_text FILE DELTA UNIT.
assert_new_text() {
  python3 -B - "$SCRIPT_DIR/tests/helpers" "$@" <<'EOF'
import sys
from pathlib import Path
sys.path.insert(0, sys.argv[1])
import deltas
file, delta, unit = sys.argv[2:]
text = next(e["fields"]["New text"] for e in deltas.parse_delta(Path(delta)) if e["unit"] == unit)
assert text.strip() and text.strip() in Path(file).read_text(), f"{file} lacks the New text of {unit}"
EOF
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

@test "fixture: the second canonization preserves the first one's edits" {
  stage_fixture

  run python3 "$DELTAS" canonize "$FEATURE" invite-expiry --date 2026-12-01
  [ "$status" -eq 0 ]
  assert_new_text "$FEATURE/invitations.md" "$FIXTURE/start/shared-calendars/changes/invite-expiry/deltas/invitations.delta.md" FR-03
  [ -f "$FEATURE/scenarios/invitation-expiry.feature" ]
  # Canonizing one change leaves the other change's files in the change.
  [ ! -e "$FEATURE/stories/US-008-decline-with-note.md" ]
  cmp "$FIXTURE/start/shared-calendars/scenarios/invitation-responses.feature" "$FEATURE/scenarios/invitation-responses.feature"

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

  # With the rebased delta, whose FR-03 holds both edits, canonization runs.
  run python3 "$DELTAS" canonize "$FEATURE" decline-with-note --date 2026-12-15 \
    --deltas "$FIXTURE/rebased/decline-with-note/deltas"
  [ "$status" -eq 0 ]
  assert_new_text "$FEATURE/invitations.md" "$FIXTURE/rebased/decline-with-note/deltas/invitations.delta.md" FR-03

  run diff -r -x log.md "$FIXTURE/expected/shared-calendars" "$FEATURE"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  rm -rf "$WORK"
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

# --- Fixture: a feature's first version ---

FIRST="$SCRIPT_DIR/tests/fixtures/first-version"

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
