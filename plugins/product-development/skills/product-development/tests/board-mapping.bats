#!/usr/bin/env bats

# Tests for the shell helpers in the GitHub Projects reference, run as
# written against a stub gh.

SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
GITHUB="$SCRIPT_DIR/references/board-mapping-github-projects.md"

# Fails unless grep runs and finds no match. A bare `! grep` mid-test never
# fails a bats test, and a missing file must not pass as "no match".
refute_grep() {
  local rc=0
  grep "$@" >/dev/null || rc=$?
  [ "$rc" -eq 1 ] || { echo "refute_grep $* exited $rc" >&2; return 1; }
}

FIXTURES="$SCRIPT_DIR/tests/fixtures/board-mapping"

setup() {
  GH_WRITES="$BATS_TEST_TMPDIR/gh-writes"
  GH_CALLS="$BATS_TEST_TMPDIR/gh-calls"
  : > "$GH_WRITES"
  : > "$GH_CALLS"
  GH_FAIL=""
  GH_SWAP=""
  SINGLE_REPO_BOARD=""
}

# Prints the GitHub reference's fenced block that contains the given text, in
# the given language, bash by default.
doc_block() {
  awk -v want="$1" -v fence="^ *\`\`\`${2:-bash}\$" '
    $0 ~ fence { inb = 1; buf = ""; hit = 0; next }
    inb && /^ *```$/ { if (hit) printf "%s", buf; inb = 0; next }
    inb { buf = buf $0 "\n"; if (index($0, want)) hit = 1 }
  ' "$GITHUB"
}

# Stands in for gh. It accepts only the exact calls the reference makes for
# project 7 of example-org, so a changed flag fails the test. Read commands
# answer with a fixture shaped like current gh output and apply --jq through
# jq, as gh does; board writes are recorded in $GH_WRITES instead of run.
# Every call, less its --jq filter, is logged to $GH_CALLS.
#   GH_FAIL=<glob>        calls matching it fail as a network error would
#   GH_SWAP=<key>:<file>  serve fixture <file> in place of <key>
gh() {
  local filter="" key i call=()
  local args=("$@")
  for ((i = 0; i < ${#args[@]}; i++)); do
    if [ "${args[i]}" = "--jq" ]; then
      filter="${args[i + 1]}"
      i=$((i + 1))
    else
      call+=("${args[i]}")
    fi
  done
  local cmd="${call[*]}"
  local pulls='repos/example-org/calendar/pulls'
  local list_re="^api --paginate $pulls\\?state=open&per_page=100\$"
  local files_re="^api --paginate $pulls/([0-9]+)/files\$"
  local commits_re="^api --paginate $pulls/([0-9]+)/commits\$"
  local pull_re="^api $pulls/([0-9]+)\$"
  echo "$cmd" >> "$GH_CALLS"
  if [ -n "$GH_FAIL" ] && [[ "$cmd" == $GH_FAIL ]]; then
    echo "gh stub: HTTP 502 for: gh $cmd" >&2
    return 1
  fi
  if [[ "$cmd" =~ ^project\ create\ --owner\ [^\ ]+\ --title\ .+\ --format\ json$ ]]; then
    key=project-view
  elif [[ "$cmd" =~ ^project\ link\ 7\ --owner\ ([^\ ]+)\ --repo\ ([^\ ]+)$ ]]; then
    # gh refuses OWNER/REPO unless OWNER is the project owner as given.
    local owner="${BASH_REMATCH[1]}" repo="${BASH_REMATCH[2]}"
    [[ "$repo" != */* || "${repo%%/*}" == "$owner" ]] || { echo "gh stub: owners differ: gh $cmd" >&2; return 1; }
    return 0
  elif [[ "$cmd" =~ ^project\ field-create\ 7\ --owner\ [^\ ]+\ --name\ Spec\ state\ --data-type\ SINGLE_SELECT\ --single-select-options\ (.+)$ ]]; then
    echo "${BASH_REMATCH[1]}" >> "$GH_WRITES"
    return 0
  elif [ "$cmd" = "project view 7 --owner example-org --format json" ]; then
    key=project-view
  elif [ "$cmd" = "project field-list 7 --owner example-org --format json" ]; then
    key=field-list
  elif [ "$cmd" = "project item-list 7 --owner example-org --limit 1000 --format json" ]; then
    key=item-list
  elif [[ "$cmd" =~ ^project\ item-edit\ --id\ [^\ ]+\ --project-id\ [^\ ]+\ --field-id\ [^\ ]+\ --single-select-option-id\ [^\ ]+$ ]]; then
    echo "$cmd" >> "$GH_WRITES"
    return 0
  elif [[ "$cmd" =~ ^pr\ view\ ([0-9]+)\ --repo\ example-org/calendar\ --json\ title,body,closingIssuesReferences$ ]]; then
    key="pr-view-${BASH_REMATCH[1]}"
  elif [[ "$cmd" =~ $list_re ]]; then
    key=pr-list
  elif [[ "$cmd" =~ $files_re ]]; then
    key="pr-files-${BASH_REMATCH[1]}"
  elif [[ "$cmd" =~ $commits_re ]]; then
    key="pr-commits-${BASH_REMATCH[1]}"
  elif [[ "$cmd" =~ $pull_re ]]; then
    key="pr-${BASH_REMATCH[1]}"
  else
    echo "gh stub: unexpected call: gh $cmd" >&2
    return 2
  fi
  [ -n "$GH_SWAP" ] && [ "${GH_SWAP%%:*}" = "$key" ] && key="${GH_SWAP#*:}"
  [ -f "$FIXTURES/$key.json" ] || { echo "gh stub: no fixture $key for: gh $cmd" >&2; return 2; }
  jq -r "${filter:-.}" "$FIXTURES/$key.json"
}

# Defines the reference's helpers against project 7 of example-org.
load_helpers() {
  OWNER=example-org
  PROJECT=7
  REPO=example-org/calendar
  local helpers
  helpers=$(doc_block 'item_id() {')
  [ -n "$helpers" ] || { echo "no helpers block in $GITHUB" >&2; return 1; }
  eval "$helpers"
}

@test "the setup commands create the project, link it under @me and add the field the helpers read" {
  local OWNER=@me REPO=example-org/calendar PROJECT="" create field
  create=$(doc_block 'gh project create' sh)
  field=$(doc_block 'gh project field-create' sh)
  [ -n "$create" ] && [ -n "$field" ]
  create=${create//<owner>/example-org}
  eval "${create//<repo>/calendar}"
  [ "$PROJECT" = 7 ]
  grep -q '^project link 7 ' "$GH_CALLS"
  eval "$field"
  [ "$(cat "$GH_WRITES")" = "$(jq -r '.fields[] | select(.name == "Spec state") | [.options[].name] | join(",")' "$FIXTURES/field-list.json")" ]
}

@test "the drift listing reads Spec state from the key gh exports for the field" {
  load_helpers
  run board_items
  [ "$status" -eq 0 ]
  grep -qxF $'PVTI_recurring\tIssue\texample-org/calendar\t201\tshared-calendars/recurring-invitations\tRatified' <<< "$output"
  grep -qxF $'PVTI_busy\tDraftIssue\t\t\tshared-calendars/busy-status (show busy, hide details)\tShaping' <<< "$output"
  grep -qxF $'PVTI_expiry_pr\tPullRequest\texample-org/calendar\t214\tshared-calendars/invite-expiry\tnone' <<< "$output"
  [ "$(grep -c . <<< "$output")" -eq 8 ]
}

@test "item_id matches only issue and draft items, never a pull request" {
  load_helpers
  # Issue #210 and promotion PR #214 share the title; only the issue counts.
  run item_id shared-calendars/invite-expiry
  [ "$status" -eq 0 ]
  [ "$output" = "PVTI_expiry" ]
  SINGLE_REPO_BOARD=yes
  run item_id shared-calendars/busy-status
  [ "$status" -eq 0 ]
  [ "$output" = "PVTI_busy" ]
}

@test "item_id matches a draft item only once the board is confirmed as single-repository" {
  load_helpers
  # A draft item has no repository; on a shared board it could be another's.
  SINGLE_REPO_BOARD=""
  run item_id shared-calendars/busy-status
  [ "$status" -ne 0 ]
  grep -q 'PVTI_busy' <<< "$output"
  SINGLE_REPO_BOARD=no
  run set_spec_state shared-calendars/busy-status Ratified
  [ "$status" -ne 0 ]
  [ ! -s "$GH_WRITES" ]
  # time-zones has an issue and a draft: an unconfirmed draft still blocks.
  run item_id shared-calendars/time-zones
  [ "$status" -ne 0 ]
  grep -q 'PVTI_zones_2' <<< "$output"
}

@test "item_id matches an issue only in the change's repository" {
  load_helpers
  # The board also holds example-org/calendar-web#57 with the same title.
  run item_id shared-calendars/invite-expiry
  [ "$status" -eq 0 ]
  [ "$output" = "PVTI_expiry" ]
  REPO=example-org/calendar-web
  run item_id shared-calendars/invite-expiry
  [ "$status" -eq 0 ]
  [ "$output" = "PVTI_expiry_web" ]
  # GitHub repository names are case-insensitive.
  REPO=Example-Org/Calendar
  run item_id shared-calendars/invite-expiry
  [ "$status" -eq 0 ]
  [ "$output" = "PVTI_expiry" ]
}

@test "item_id fails unless exactly one item matches" {
  load_helpers
  SINGLE_REPO_BOARD=yes
  run item_id shared-calendars/time-zones
  [ "$status" -ne 0 ]
  grep -q 'PVTI_zones_1' <<< "$output"
  run item_id shared-calendars/no-such-change
  [ "$status" -ne 0 ]
  # A prefix of an identity is not a match.
  run item_id shared-calendars/invite
  [ "$status" -ne 0 ]
}

@test "set_spec_state writes once for one eligible item and never otherwise" {
  load_helpers
  run set_spec_state shared-calendars/invite-expiry "In review"
  [ "$status" -eq 0 ]
  # The whole write log: one write, so a repeated write fails too.
  [ "$(cat "$GH_WRITES")" = "project item-edit --id PVTI_expiry --project-id PVT_kwDOexample7 --field-id PVTSSF_spec_state --single-select-option-id OPT_in_review" ] \
    || { echo "writes: $(cat "$GH_WRITES")" >&2; return 1; }
  : > "$GH_WRITES"
  run set_spec_state shared-calendars/time-zones Ratified
  [ "$status" -ne 0 ]
  run set_spec_state shared-calendars/no-such-change Ratified
  [ "$status" -ne 0 ]
  run set_spec_state shared-calendars/invite-expiry Approved
  [ "$status" -ne 0 ]
  [ ! -s "$GH_WRITES" ]
}

@test "board helpers stop when the board listing holds fewer items than the board" {
  load_helpers
  GH_SWAP='item-list:item-list-truncated'
  run board_items
  [ "$status" -ne 0 ]
  grep -q 'listed 1 of 1200 items' <<< "$output"
  # The one listed item would match, but a truncated listing can hide a duplicate.
  run item_id shared-calendars/invite-expiry
  [ "$status" -ne 0 ]
  run set_spec_state shared-calendars/invite-expiry Ratified
  [ "$status" -ne 0 ]
  [ ! -s "$GH_WRITES" ]
}

@test "board helpers stop with a non-zero exit when a read fails" {
  load_helpers
  GH_FAIL='project item-list *'
  run board_items
  [ "$status" -ne 0 ]
  run set_spec_state shared-calendars/invite-expiry Ratified
  [ "$status" -ne 0 ]
  GH_FAIL='project field-list *'
  run set_spec_state shared-calendars/invite-expiry Ratified
  [ "$status" -ne 0 ]
  [ ! -s "$GH_WRITES" ]
  GH_FAIL='api --paginate */pulls/230/files'
  run promotion_change 230
  [ "$status" -ne 0 ]
  run promotion_prs
  [ "$status" -ne 0 ]
  GH_FAIL='api --paginate */pulls?state=open*'
  run promotion_prs
  [ "$status" -ne 0 ]
}

@test "promotion_prs lists open pull requests page by page" {
  load_helpers
  run promotion_prs
  [ "$status" -eq 0 ]
  grep -qxF 'api --paginate repos/example-org/calendar/pulls?state=open&per_page=100' "$GH_CALLS"
}

@test "promotion_prs finds renamed and rewritten promotions of one change" {
  load_helpers
  run promotion_prs
  [ "$status" -eq 0 ]
  # 214 moves its files with git renames; 230 is a removal plus an addition.
  # 222 promotes nothing; 233 moves one change's files into another change.
  [ "$output" = $'214\tshared-calendars/invite-expiry\n230\tcalendar-links/embed' ] \
    || { echo "got: $output" >&2; return 1; }
}

@test "promotion_change stops when it reads fewer files than the pull request changed" {
  load_helpers
  run promotion_change 214
  [ "$status" -eq 0 ]
  [ "$output" = "shared-calendars/invite-expiry" ]
  grep -qxF 'api repos/example-org/calendar/pulls/214' "$GH_CALLS"
  # The REST files endpoint lists at most 3,000 files.
  GH_SWAP='pr-214:pr-214-over-cap'
  run promotion_change 214
  [ "$status" -ne 0 ]
  grep -q 'read 4 of 3500 files' <<< "$output"
  GH_SWAP=""
  GH_FAIL='api */pulls/214'
  run promotion_change 214
  [ "$status" -ne 0 ]
}

@test "every gh pr and gh api call in the shell blocks names the repository from setup" {
  # Without it, gh acts on the current directory's remote, which may not be $REPO.
  local calls
  calls=$(awk '/^ *```(sh|bash)$/ { inb = 1; next } inb && /^ *```$/ { inb = 0; next } inb' "$GITHUB" |
    grep -E '(^|[^[:alnum:]_])gh (pr|api) ')
  [ -n "$calls" ]
  refute_grep -vE 'gh pr [a-z]+ [^ ]+ --repo "\$REPO"|gh api (--paginate )?"repos/\$REPO/' <<< "$calls"
}

@test "closing_refs passes plain references and flags every way a merge closes an issue" {
  load_helpers
  run closing_refs 214
  [ "$status" -eq 0 ]
  [ -z "$output" ] || { echo "got: $output" >&2; return 1; }
  # 230: a closing keyword in a commit message and a Development-sidebar link.
  run closing_refs 230
  grep -qxF 'commit 2a4c6e8: Closes #301' <<< "$output"
  grep -qxF 'closes on merge: https://github.com/example-org/calendar/issues/301' <<< "$output"
  # 233: a closing keyword in the PR body, with a cross-repository reference.
  run closing_refs 233
  grep -qxF 'title or body: Fixes example-org/calendar#305' <<< "$output"
}

@test "closing_refs reads every commit through the paginated REST API" {
  load_helpers
  run closing_refs 230
  [ "$status" -eq 0 ]
  grep -qxF 'api repos/example-org/calendar/pulls/230' "$GH_CALLS"
  grep -qxF 'api --paginate repos/example-org/calendar/pulls/230/commits' "$GH_CALLS"
  grep -qxF 'pr view 230 --repo example-org/calendar --json title,body,closingIssuesReferences' "$GH_CALLS"
}

@test "closing_refs treats a failed or incomplete read as not cleared" {
  load_helpers
  GH_FAIL='api --paginate */pulls/214/commits'
  run closing_refs 214
  [ "$status" -ne 0 ]
  GH_FAIL='pr view 214 *'
  run closing_refs 214
  [ "$status" -ne 0 ]
  GH_FAIL='api */pulls/214'
  run closing_refs 214
  [ "$status" -ne 0 ]
  # The REST endpoint lists at most 250 commits: fewer read than the PR holds.
  GH_FAIL=""
  GH_SWAP='pr-214:pr-214-over-cap'
  run closing_refs 214
  [ "$status" -ne 0 ]
  grep -q 'read 1 of 300 commits' <<< "$output"
}

@test "promotion_pr_closers names the promotion PR and the issue each reference closes" {
  load_helpers
  run promotion_pr_closers
  [ "$status" -eq 0 ]
  [ "$output" = "Promotion PR #230 (calendar-links/embed): closes on merge: https://github.com/example-org/calendar/issues/301
Promotion PR #230 (calendar-links/embed): commit 2a4c6e8: Closes #301" ] \
    || { echo "got: $output" >&2; return 1; }
  GH_FAIL='api --paginate */pulls/230/commits'
  run promotion_pr_closers
  [ "$status" -ne 0 ]
}

@test "the stub gh rejects a call whose flags differ from the reference's" {
  run gh project item-list 7 --owner example-org --format json
  [ "$status" -eq 2 ]
  run gh project view 7 --owner other-org --format json
  [ "$status" -eq 2 ]
  run gh project item-edit --id PVTI_expiry --project-id PVT_kwDOexample7 --field-id PVTSSF_spec_state
  [ "$status" -eq 2 ]
  [ ! -s "$GH_WRITES" ]
}
