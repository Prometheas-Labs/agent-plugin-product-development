#!/usr/bin/env bats

# Tests for board mapping: the system-neutral model that maps change states
# to a project board, and the GitHub Projects reference.

SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../../.." && pwd)"
MODEL="$SCRIPT_DIR/references/board-mapping.md"
GITHUB="$SCRIPT_DIR/references/board-mapping-github-projects.md"
STATES=(Idea Shaping "In review" Ratified Shipped Canonized Dropped)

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

# Prints the state rows of a change-states table: the state, where the change
# sits and the signal, ignoring any later columns.
state_rows() {
  awk -F'|' '/^\| (Idea|Shaping|In review|Ratified|Shipped|Canonized|Dropped) \|/ {
    print $2 "|" $3 "|" $4
  }' "$1"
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

# Prints the GitHub reference's fenced sh or bash block that contains the given text.
doc_block() {
  awk -v want="$1" '
    /^ *```(sh|bash)$/ { inb = 1; buf = ""; hit = 0; next }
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
  if [ "$cmd" = "project view 7 --owner example-org --format json" ]; then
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

# --- The neutral model ---

@test "the walkthrough names the action beside the promotion PR number it closes" {
  grep -qF 'The maintainer closes the promotion PR, #214, without merging' "$GITHUB"
  refute_grep -qF 'The maintainer closes #214 without merging' "$GITHUB"
}

@test "SKILL.md links the board-mapping model and the GitHub Projects reference" {
  local skill="$SCRIPT_DIR/SKILL.md"
  grep -qF '](references/board-mapping.md)' "$skill"
  grep -qF '](references/board-mapping-github-projects.md)' "$skill"
  [ -f "$MODEL" ]
  [ -f "$GITHUB" ]
}

@test "the model reuses the change-states table, word for word" {
  local theirs ours
  theirs=$(state_rows "$SCRIPT_DIR/references/changes-and-deltas.md")
  ours=$(state_rows "$MODEL")
  [ "$(wc -l <<< "$theirs")" -eq 7 ]
  [ "$theirs" = "$ours" ] || { diff <(echo "$theirs") <(echo "$ours") >&2; return 1; }
  grep -q '(changes-and-deltas.md#change-states)' "$MODEL"
}

@test "the model names the event that moves each state" {
  local state
  for state in "${STATES[@]}"; do
    grep -qE "^\| .* \| $state( |\$)" <<< "$(sed -n '/^## Board moves/,/^## /p' "$MODEL")" \
      || { echo "no board move into $state" >&2; return 1; }
  done
  grep -q "Read paths and log entries from the default branch" <<< "$(joined "$MODEL")"
}

@test "the model states the closed-PR rule" {
  local text
  text=$(joined "$MODEL")
  grep -q "## Closed promotion PRs" "$MODEL"
  grep -q "A promotion PR closed without merging returns the change to Shaping" <<< "$text"
  grep -q "Promotion PR closed without merging" <<< "$text"
  grep -q '`features/log.md`' <<< "$text"
}

@test "a promotion PR closed and dropped gets both lineage entries before the item moves" {
  local text events
  text=$(joined "$MODEL")
  grep -q 'the lineage log gets both entries: the "Promotion PR closed without merging" entry, with the outcome Dropped, and a "Dropped change" entry' <<< "$text"
  grep -q "The item moves to Dropped only once the PR that deletes the shaping directory and adds the Dropped change entry merges" <<< "$text"
  refute_grep -q 'the item moves to Dropped once that deletion lands' "$MODEL"
  events=$(sed -n '/^## Event moves/,/^## /p' "$GITHUB")
  grep -qE '^\| A promotion PR closes, and the change is dropped \|.*Promotion PR closed without merging.*Dropped change.*\| Dropped \|$' <<< "$events"
}

@test "the model states that the repository wins and every board write needs approval" {
  local text
  text=$(joined "$MODEL")
  grep -q "## The repository wins" "$MODEL"
  grep -q "The repository is the authority: paths, the promotion PR's state, and the feature-log entry that records the ship signal" <<< "$text"
  grep -q "When the board disagrees, the repository wins" <<< "$text"
  grep -q "Every board write needs the maintainer's approval" <<< "$text"
  grep -q "Never change the repository to match the board" <<< "$text"
  grep -q "No sync bot or automation moves an item on its own" <<< "$text"
}

@test "the model keeps one item per change and never uses the promotion PR" {
  local text
  text=$(joined "$MODEL")
  grep -q "## One item per change" "$MODEL"
  grep -q "Each change has one board item, an issue or a draft item, never its promotion PR" <<< "$text"
  grep -q 'A single-select field, "Spec state", holds the state' <<< "$text"
  grep -q "A merged promotion PR means Ratified, not done" <<< "$text"
  grep -q '`{feature}/{change}`' <<< "$text"
  grep -qi "never a closing keyword" <<< "$text"
}

@test "the model states plainly that delivery states are out of scope" {
  local text
  text=$(joined "$MODEL")
  grep -q "## Spec states only" "$MODEL"
  grep -q "This mapping covers spec states. Delivery states" <<< "$text"
  grep -q "are out of scope" <<< "$text"
  grep -q "separate fields" <<< "$text"
}

@test "the model lists the GitHub Projects reference" {
  grep -q '(board-mapping-github-projects.md)' "$MODEL"
}

# --- GitHub Projects ---

@test "GitHub Projects setup creates the Spec state field with the seven states in order" {
  grep -q '^## Setup' "$GITHUB"
  grep -q 'gh project field-create' "$GITHUB"
  grep -q -- '--data-type SINGLE_SELECT' "$GITHUB"
  grep -q -- '--single-select-options "Idea,Shaping,In review,Ratified,Shipped,Canonized,Dropped"' "$GITHUB"
  grep -q 'gh project item-add' "$GITHUB"
  grep -q 'gh project item-create' "$GITHUB"
  grep -q 'gh auth refresh -s project' "$GITHUB"
}

@test "GitHub Projects setup links the repository by bare name, which works with @me" {
  local section
  section=$(sed -n '/^## Setup/,/^## /p' "$GITHUB")
  # gh project link rejects --owner @me with --repo OWNER/REPO: the owners differ.
  grep -q 'gh project link "$PROJECT" --owner "$OWNER" --repo <repo>$' <<< "$section"
  refute_grep -qE 'gh project link .*--repo [^ ]*/' "$GITHUB"
  grep -q 'the bare repository name' <<< "$(tr -s '\n ' '  ' <<< "$section")"
}

@test "GitHub Projects reference keeps built-in workflows off the Spec state field" {
  local section
  section=$(sed -n '/^## Built-in workflows/,/^## /p' "$GITHUB")
  for workflow in "Item closed" "Pull request merged" "Auto-close issue" "Auto-add to project" "Auto-archive items"; do
    grep -q "^| $workflow" <<< "$section" || { echo "workflow table misses $workflow" >&2; return 1; }
  done
  grep -q 'write only the \*\*Status\*\* field' <<< "$(tr -s '\n ' '  ' <<< "$section")"
  grep -q 'Never hold spec states in \*\*Status\*\*' <<< "$(tr -s '\n ' '  ' <<< "$section")"
}

@test "GitHub Projects reference turns off every workflow that can change a tracked item" {
  local section text
  section=$(sed -n '/^## Built-in workflows/,/^## /p' "$GITHUB")
  text=$(tr -s '\n ' '  ' <<< "$section")
  # Each built-in workflow writes Status, archives, adds or closes: all board
  # writes without approval. None may touch a change's item.
  grep -q "Turn off every built-in workflow and sync that can change a change's item" <<< "$text"
  grep -q 'give changes a project of their own' <<< "$text"
  for workflow in "Item closed" "Item reopened" "Item added to project" "Pull request merged" \
      "Code changes requested" "Code review approved" "Auto-close issue" \
      "Auto-add to project" "Auto-add sub-issues to project" "Auto-archive items" \
      "Pull request linked to issue" "Sync with issue status"; do
    grep -qE "^\| $workflow \|.*\| Off" <<< "$section" \
      || { echo "workflow table does not turn off $workflow" >&2; return 1; }
  done
  refute_grep -qi 'harmless' "$GITHUB"
  refute_grep -q 'Leave it to the implementation workflow' "$GITHUB"
  refute_grep -qi 'merged workflow fires' "$GITHUB"
}

@test "GitHub Projects setup keeps the new project's number for the link step" {
  local section
  section=$(sed -n '/^## Setup/,/^## /p' "$GITHUB")
  grep -qxF 'PROJECT=$(gh project create --owner "$OWNER" --title "<Product> changes" --format json --jq .number)' <<< "$section"
  [ "$(grep -n 'PROJECT=$(gh project create' <<< "$section" | cut -d: -f1)" -lt \
    "$(grep -n 'gh project link "$PROJECT"' <<< "$section" | cut -d: -f1)" ]
}

@test "GitHub Projects setup turns automation off before it adds any item" {
  local section text check add
  section=$(sed -n '/^## Setup/,/^## /p' "$GITHUB")
  text=$(tr -s '\n ' '  ' <<< "$section")
  check=$(grep -n 'Before adding any item' <<< "$section" | head -1 | cut -d: -f1)
  add=$(grep -n 'gh project item-add' <<< "$section" | head -1 | cut -d: -f1)
  [ -n "$check" ] && [ -n "$add" ] && [ "$check" -lt "$add" ] \
    || { echo "automation check at line ${check:-none}, first item-add at ${add:-none}" >&2; return 1; }
  grep -q 'gh issue view <n> --repo "$REPO" --json projectItems' <<< "$section"
  grep -q "every project that holds the change's issue" <<< "$text"
  grep -q 'Sync with issue status' <<< "$text"
  grep -q '`gh issue view`' <<< "$(sed -n 5p "$GITHUB")"
  # A second project that syncs or auto-closes can close the change's issue.
  grep -q 'Auto-close issue or Sync with issue status would close the issue' <<< "$(joined "$GITHUB")"
  grep -q 'gh issue view 210 --repo example-org/calendar --json projectItems' \
    <<< "$(sed -n '/^### Idea/,/^### /p' "$GITHUB")"
}

@test "GitHub Projects setup checks sub-issue auto-add and never trusts an empty project listing" {
  local text idea
  text=$(joined "$GITHUB")
  # Auto-add sub-issues on the parent's project can add the change's issue there.
  grep -q 'confirm that Auto-close issue, Sync with issue status and Auto-add sub-issues to project are off on each project that holds the issue, and on each project that holds its parent issue' <<< "$text"
  # gh lists only the projects its token can read.
  grep -q 'an empty listing does not prove the issue is on no other project' <<< "$text"
  grep -q 'ask the maintainer to confirm which projects hold it' <<< "$text"
  idea=$(tr -s '\n ' '  ' <<< "$(sed -n '/^### Idea/,/^### /p' "$GITHUB")")
  grep -q 'the maintainer confirms that #210 is on no other project and has no parent issue' <<< "$idea"
  refute_grep -q 'no other project can close #210' "$GITHUB"
}

@test "GitHub Projects reference maps forge and repository events to states" {
  local section
  section=$(sed -n '/^## Event moves/,/^## /p' "$GITHUB")
  for state in "${STATES[@]}"; do
    grep -qE "\| $state \|\$" <<< "$section" || { echo "event table misses $state" >&2; return 1; }
  done
}

@test "GitHub Projects reference corrects drift with gh only after approval" {
  local section text
  section=$(sed -n '/^## Correcting drift/,/^## /p' "$GITHUB")
  text=$(tr -s '\n ' '  ' <<< "$section")
  # Corrections go through the set_spec_state helper, which wraps item-edit.
  grep -q '^set_spec_state() {' "$GITHUB"
  grep -q 'gh project item-edit --id' "$GITHUB"
  grep -q 'set_spec_state shared-calendars/' <<< "$section"
  grep -q 'gh pr list' <<< "$section"
  grep -q 'closingIssuesReferences' "$GITHUB"
  grep -q "Run no \`gh project\` write until the maintainer approves" <<< "$text"
}

@test "the drift listing reads Spec state from the key gh exports for the field" {
  load_helpers
  run board_items
  [ "$status" -eq 0 ]
  grep -qxF $'PVTI_recurring\tIssue\texample-org/calendar\t201\tshared-calendars/recurring-invitations\tRatified' <<< "$output"
  grep -qxF $'PVTI_busy\tDraftIssue\t\t\tshared-calendars/busy-status (show busy, hide details)\tShaping' <<< "$output"
  grep -qxF $'PVTI_expiry_pr\tPullRequest\texample-org/calendar\t214\tshared-calendars/invite-expiry\tnone' <<< "$output"
  [ "$(grep -c . <<< "$output")" -eq 8 ]
  # gh lowercases only the first letter of a field's name to make its key.
  grep -q 'the "Spec state" field exports as `spec state`' <<< "$(joined "$GITHUB")"
  grep -q '^board_items$' <<< "$(sed -n '/^## Correcting drift/,/^## /p' "$GITHUB" | sed 's/^ *//')"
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
  grep -q 'SINGLE_REPO_BOARD=no' "$GITHUB"
  grep -q 'Set `SINGLE_REPO_BOARD=yes` only after the maintainer confirms' <<< "$(joined "$GITHUB")"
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
  local text
  text=$(joined "$GITHUB")
  grep -q 'REPO=<owner>/<repo>' "$GITHUB"
  grep -q 'Use a draft item only on a board dedicated to one repository' <<< "$text"
  grep -q "with the item's repository and number" <<< "$text"
  grep -q 'example-org/calendar#198' <<< "$(sed -n '/^### Drift/,$p' "$GITHUB")"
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
  refute_grep -q 'gh pr list --state open' "$GITHUB"
}

@test "promotion_prs finds renamed and rewritten promotions of one change" {
  load_helpers
  run promotion_prs
  [ "$status" -eq 0 ]
  # 214 moves its files with git renames; 230 is a removal plus an addition.
  # 222 promotes nothing; 233 moves one change's files into another change.
  [ "$output" = $'214\tshared-calendars/invite-expiry\n230\tcalendar-links/embed' ] \
    || { echo "got: $output" >&2; return 1; }
  grep -q 'gh api --paginate "repos/$REPO/pulls/$1/files"' "$GITHUB"
  refute_grep -q 'files\[\]\.path' "$GITHUB"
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
  grep -q 'the files endpoint lists at most 3,000' <<< "$(joined "$GITHUB")"
}

@test "every GitHub read and write names the repository from setup" {
  # gh api fills {owner}/{repo} from the current directory's remote, which
  # may not be $REPO; bind each call to $REPO instead.
  refute_grep -qF '{owner}/{repo}' "$GITHUB"
  local calls
  calls=$(awk '/^ *```(sh|bash)$/ { inb = 1; next } inb && /^ *```$/ { inb = 0; next } inb' "$GITHUB" |
    grep -E '(^|[^[:alnum:]_])gh (pr|api) ')
  [ -n "$calls" ]
  refute_grep -vE 'gh pr [a-z]+ [^ ]+ --repo "\$REPO"|gh api (--paginate )?"repos/\$REPO/' <<< "$calls"
  local rows
  rows=$(sed -n '/^## Event moves/,/^## /p' "$GITHUB" | grep -F 'gh pr view')
  [ "$(grep -c . <<< "$rows")" -eq 3 ]
  refute_grep -vF 'gh pr view <n> --repo "$REPO" --json state' <<< "$rows"
}

@test "the helpers block is fenced as bash and says it needs bash" {
  # Here-strings and $'...' quoting fail under sh and Dash.
  [ "$(awk '/^```/ { fence = $0 } /^item_id\(\) \{/ { print fence; exit }' "$GITHUB")" = '```bash' ]
  grep -q 'The helpers need bash' <<< "$(joined "$GITHUB")"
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
  # gh pr view --json commits returns only the first 100 commits.
  refute_grep -q 'title,body,commits' "$GITHUB"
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
  grep -q 'If `closing_refs` exits non-zero, the PR is not cleared' <<< "$(joined "$GITHUB")"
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
  # #301 is not the issue tracking calendar-links/embed: a closer can name any issue.
  local text
  text=$(joined "$GITHUB")
  grep -q 'That issue may not be the one tracking the change' <<< "$text"
  refute_grep -q 'A promotion PR with a closing reference would close the change' "$GITHUB"
}

@test "promotion PRs are checked for closing references before they merge" {
  local model github events
  model=$(joined "$MODEL")
  github=$(joined "$GITHUB")
  grep -q "in the PR body and in every commit message" <<< "$model"
  grep -q "no closing link set on the forge, such as GitHub's Development sidebar" <<< "$model"
  grep -q "Check this before the promotion PR merges" <<< "$model"
  events=$(sed -n '/^## Event moves/,/^## /p' "$GITHUB")
  grep -q '`closing_refs <n>` prints nothing' <<< "$events"
  grep -q 'run `closing_refs` again just before the maintainer merges' <<< "$github"
  grep -q '^promotion_pr_closers$' <<< "$(sed -n '/^## Correcting drift/,/^## /p' "$GITHUB" | sed 's/^ *//')"
}

@test "GitHub Projects walkthrough reopens the original promotion PR and moves it back to In review" {
  local walkthrough again
  walkthrough=$(sed -n '/^## Walkthrough/,$p' "$GITHUB")
  again=$(sed -n '/^### In review again/,/^### /p' "$GITHUB")
  grep -qF 'gh pr reopen 214 --repo "$REPO"' <<< "$again"
  grep -qF 'gh pr view 214 --repo "$REPO" --json state --jq .state' <<< "$again"
  grep -q '^OPEN$' <<< "$again"
  grep -q 'closing_refs 214' <<< "$again"
  grep -q 'set_spec_state shared-calendars/invite-expiry "In review"' <<< "$again"
  refute_grep -q '#219' "$GITHUB"
  grep -q '#214 merges, and the change is in' <<< "$walkthrough"
}

@test "GitHub Projects walkthrough writes Shipped on approval before Canonized" {
  local shipped
  shipped=$(sed -n '/^### Shipped/,/^### /p' "$GITHUB")
  grep -q 'set_spec_state shared-calendars/invite-expiry "Shipped"' <<< "$shipped"
  grep -qi 'approv' <<< "$shipped"
  [ "$(grep -n 'set_spec_state shared-calendars/invite-expiry "Shipped"' "$GITHUB" | cut -d: -f1)" -lt \
    "$(grep -n 'set_spec_state shared-calendars/invite-expiry "Canonized"' "$GITHUB" | cut -d: -f1)" ]
}

@test "GitHub Projects walkthrough labels the closed promotion PR in its lineage entry" {
  grep -qxF -- '  - PR: #214 (promotion PR for invitation expiry)' "$GITHUB"
}

@test "GitHub Projects walkthrough covers each transition against an example board" {
  local section
  section=$(sed -n '/^## Walkthrough/,$p' "$GITHUB")
  for step in "Idea" "Shaping" "In review" "Promotion PR closed without merging" \
      "Ratified" "Shipped" "Canonized" "Dropped" "Drift"; do
    grep -q "^### .*$step" <<< "$section" || { echo "walkthrough misses $step" >&2; return 1; }
  done
  grep -q 'shared-calendars/invite-expiry' <<< "$section"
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

# --- Wiring ---

@test "the development guide runs the board-mapping suite" {
  grep -q 'bats plugins/product-development/skills/product-development/tests/board-mapping.bats' \
    "$REPO_ROOT/docs/development.md"
}

@test "the development guide lists jq in the dev shell, which the board-mapping suite needs" {
  grep -q 'pkgs.jq' "$REPO_ROOT/flake.nix"
  grep -q 'provides `python313`, `bats`, `jq`, and `node`' <<< "$(joined "$REPO_ROOT/docs/development.md")"
}

@test "board mapping names no Jira or Linear reference as delivered" {
  refute_grep -qE 'board-mapping-(jira|linear)' "$MODEL" "$GITHUB" "$SCRIPT_DIR/SKILL.md"
}
