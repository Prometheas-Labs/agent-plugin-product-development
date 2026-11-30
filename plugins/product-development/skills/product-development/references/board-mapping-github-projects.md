# Board Mapping: GitHub Projects

Load this reference with [board-mapping.md](board-mapping.md) when the project's board is a GitHub project. The model, the closed-PR rule and the repository-wins rule are in that file; this one says how to apply them with GitHub Projects and the `gh` CLI. Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

Every `gh project` command below that writes to the board runs only after the maintainer approves that write. Read-only commands (`gh project view`, `field-list` and `item-list`, `gh issue view`, `gh pr view` and the `gh api` reads below) need no approval.

## Setup

`gh` needs the `project` scope. Check with `gh auth status`; if the scope is missing, tell the maintainer that the next command opens a browser authorization for GitHub Projects access, then run:

```sh
gh auth refresh -s project
```

Name the project, its owner and the repository once per session. `OWNER` is the organization or user that owns the project; use `@me` for a project you own. `REPO` is the repository whose `docs/product/` holds the changes. Every `gh pr` command and REST call below names it, with `--repo "$REPO"` or `repos/$REPO/`, so it reads that repository whichever directory the shell is in.

```sh
OWNER=<org-or-user>
PROJECT=<project-number>   # for a new board, set below
REPO=<owner>/<repo>
SINGLE_REPO_BOARD=no       # yes only once the maintainer confirms; see draft items below
```

For a new board, create the project, keep its number in `PROJECT`, and link it to the repository. For an existing board, skip to the field. Pass the bare repository name to `--repo`: `gh` looks it up under the project's owner. With `OWNER=@me`, a full `OWNER/REPO` fails `gh`'s check that both name the same owner, because `@me` is not a login.

```sh
PROJECT=$(gh project create --owner "$OWNER" --title "<Product> changes" --format json --jq .number)
gh project link "$PROJECT" --owner "$OWNER" --repo <repo>
```

Add the "Spec state" field, a single-select field whose options are the seven change states in order:

```sh
gh project field-create "$PROJECT" --owner "$OWNER" --name "Spec state" \
  --data-type SINGLE_SELECT \
  --single-select-options "Idea,Shaping,In review,Ratified,Shipped,Canonized,Dropped"
```

Before adding any item, turn off automation. On this project, turn off every workflow in [Built-in workflows](#built-in-workflows), Sync with issue status included. Then check every project that holds the change's issue, not only this one: an issue can sit on several projects, and a workflow on any of them can close it. List the projects that hold an issue:

```sh
gh issue view <n> --repo "$REPO" --json projectItems --jq '.projectItems[].title'
```

The listing shows only the projects the `gh` token can read. A project the token can't see, such as one owned by another organization, is left out, so an empty listing does not prove the issue is on no other project. Unless the maintainer confirms that the token can read every project that could hold the issue, ask the maintainer to confirm which projects hold it.

Then ask the maintainer to confirm that Auto-close issue, Sync with issue status and Auto-add sub-issues to project are off on each project that holds the issue, and on each project that holds its parent issue, if it has one: Auto-add sub-issues to project adds an issue to a project through its parent. Add no item until every check passes.

Add one item per change, titled with the change's identity. Track the change with an issue, or with a draft item when it has no issue. Use a draft item only on a board dedicated to one repository: a draft item has no repository, so on a board shared by several, two repositories' changes with the same identity can't be told apart. Set `SINGLE_REPO_BOARD=yes` only after the maintainer confirms that the board holds this repository's changes and no other's. Until then, the helpers below match no draft item, and stop when a draft item carries the change's identity.

```sh
# An issue that tracks the change
gh project item-add "$PROJECT" --owner "$OWNER" --url https://github.com/<owner>/<repo>/issues/<n>

# A draft item
gh project item-create "$PROJECT" --owner "$OWNER" \
  --title "shared-calendars/invite-expiry" --body "Change: docs/product/shaping/shared-calendars--invite-expiry/"
```

Never add a promotion PR to the board.

These helpers list the board, look up the IDs that `gh project item-edit` takes, find promotion PRs and check them for closing references. They were checked against `gh` 2.100. In `gh project item-list --format json`, each field's value sits under a key made from the field's name with only its first letter lowercased, so the "Spec state" field exports as `spec state` (a field named "Spec State" would export as `spec State`). The helpers need bash: they use here-strings and `$'…'` quoting, which `sh` and Dash can't parse.

```bash
PROJECT_ID=$(gh project view "$PROJECT" --owner "$OWNER" --format json --jq .id)
FIELD_ID=$(gh project field-list "$PROJECT" --owner "$OWNER" --format json \
  --jq '.fields[] | select(.name == "Spec state") | .id')

# Every helper exits non-zero, and says why, when a read fails or comes back
# incomplete. Treat that as "not checked": stop and report, and never act on
# what it printed.

# board_items: one line per item: item ID, content type, repository, number,
# title, Spec state. Stops if the listing holds fewer items than the board.
board_items() {
  gh project item-list "$PROJECT" --owner "$OWNER" --limit 1000 --format json --jq '
    if (.items | length) < .totalCount
    then error("board_items: listed \(.items | length) of \(.totalCount) items")
    else .items[] | [.id, .content.type, .content.repository, .content.number,
                     .content.title, (."spec state" // "none")] | @tsv
    end'
}

# item_id <feature>/<change>: the ID of the one item whose title is that
# identity or starts with it and a space: an issue in $REPO, with the
# repository name compared case-insensitively, or a draft item when
# SINGLE_REPO_BOARD=yes. Fails unless exactly one matches, and fails when a
# draft item matches on a board not confirmed as single-repository.
item_id() {
  local items rows ids
  items=$(board_items) || return 1
  rows=$(printf '%s\n' "$items" | awk -F'\t' -v want="$1" -v repo="$REPO" '
    (($2 == "Issue" && tolower($3) == tolower(repo)) || $2 == "DraftIssue") &&
    ($5 == want || index($5, want " ") == 1) { print $2, $1 }')
  if [ "$SINGLE_REPO_BOARD" != yes ] && grep -q '^DraftIssue ' <<< "$rows"; then
    echo "item_id $1: draft item matches, but the board is not confirmed as $REPO's alone:" \
      $(awk '$1 == "DraftIssue" { print $2 }' <<< "$rows") >&2
    return 1
  fi
  ids=$(awk '{ print $2 }' <<< "$rows")
  if [ "$(printf '%s' "$ids" | grep -c .)" -ne 1 ]; then
    echo "item_id $1: want one issue in $REPO or draft item, found:" ${ids:-none} >&2
    return 1
  fi
  printf '%s\n' "$ids"
}

# set_spec_state <feature>/<change> <state>: set the change's one item to that
# state. Writes nothing unless the item and the state's option are both found.
set_spec_state() {
  local item option
  item=$(item_id "$1") || return 1
  option=$(gh project field-list "$PROJECT" --owner "$OWNER" --format json \
    --jq ".fields[] | select(.name == \"Spec state\") | .options[] | select(.name == \"$2\") | .id") || return 1
  if [ -z "$option" ]; then
    echo "set_spec_state: Spec state has no option named $2" >&2
    return 1
  fi
  if [ -z "$PROJECT_ID" ] || [ -z "$FIELD_ID" ]; then
    echo "set_spec_state: PROJECT_ID or FIELD_ID is empty; look them up again" >&2
    return 1
  fi
  gh project item-edit --id "$item" --project-id "$PROJECT_ID" \
    --field-id "$FIELD_ID" --single-select-option-id "$option"
}

# promotion_change <pr-number>: the change a pull request promotes, as
# {feature}/{change}. A file counts when it leaves shaping/{feature}--{change}/
# (renamed away or removed) and one arrives in features/{feature}/changes/{change}/
# (renamed in or added), for the same feature and change. Exits non-zero when
# it reads fewer files than the pull request changed.
promotion_change() {
  local total moves got
  total=$(gh api "repos/$REPO/pulls/$1" --jq .changed_files) || return 1
  # One "file" line per file read, then one line per move out of shaping or into changes.
  moves=$(gh api --paginate "repos/$REPO/pulls/$1/files" --jq '.[]
    | "file",
      (select(.status == "renamed" or .status == "removed")
       | (.previous_filename // .filename)
       | capture("^docs/product/shaping/(?<dir>[^/]+)/") | "from \(.dir)"),
      (select(.status == "renamed" or .status == "added")
       | .filename | select(startswith("docs/product/features/") and (contains("/changes/archive/") | not))
       | capture("^docs/product/features/(?<f>[^/]+)/changes/(?<c>[^/]+)/")
       | "to \(.f)--\(.c) \(.f)/\(.c)")') || return 1
  got=$(grep -cx 'file' <<< "$moves")
  if [ "$got" -ne "$total" ]; then
    echo "promotion_change $1: read $got of $total files; check the rest by hand" >&2
    return 1
  fi
  printf '%s\n' "$moves" |
    awk '$1 == "from" { from[$2] = 1 } $1 == "to" { to[$2] = $3 }
         END { for (dir in to) if (dir in from) print to[dir] }' | sort
}

# closing_refs <pr-number>: everything that would close an issue when the pull
# request merges: closing keywords in its title, body or commit messages, and the
# issues GitHub links to close (keywords and Development-sidebar links).
# Prints nothing when the pull request uses plain references only. Exits
# non-zero when a read fails or misses commits: the PR is then not cleared.
closing_refs() {
  local closers total commits got
  closers='def closers: [scan("(?i)\\b(?:close[sd]?|fix(?:e[sd])?|resolve[sd]?):?\\s+(?:https://github\\.com/[\\w.-]+/[\\w.-]+/issues/|(?:[\\w.-]+/[\\w.-]+)?#)[0-9]+")] | .[];'
  total=$(gh api "repos/$REPO/pulls/$1" --jq .commits) || return 1
  # One bare SHA line per commit read, then one line per closing keyword in it.
  commits=$(gh api --paginate "repos/$REPO/pulls/$1/commits" --jq "$closers"'
    .[] | .sha[0:7] as $sha | $sha, (.commit.message | closers | "commit \($sha): \(.)")') || return 1
  got=$(grep -cv '^commit ' <<< "$commits")
  if [ "$got" -ne "$total" ]; then
    echo "closing_refs $1: read $got of $total commits; check the rest by hand" >&2
    return 1
  fi
  gh pr view "$1" --repo "$REPO" --json title,body,closingIssuesReferences --jq "$closers"'
    ((.title, .body) | closers | "title or body: \(.)"),
    (.closingIssuesReferences[] | "closes on merge: \(.url)")' || return 1
  grep '^commit ' <<< "$commits" || true
}

# promotion_prs: each open promotion PR and the change it promotes, tab-separated
promotion_prs() {
  local prs pr changes
  prs=$(gh api --paginate "repos/$REPO/pulls?state=open&per_page=100" \
    --jq '.[].number') || return 1
  while read -r pr; do
    [ -n "$pr" ] || continue
    changes=$(promotion_change "$pr") || return 1
    [ -z "$changes" ] || printf '%s\n' "$changes" | awk -v pr="$pr" '{ print pr "\t" $0 }'
  done <<< "$prs"
}

# promotion_pr_closers: each closing reference in an open promotion PR, one per
# line, prefixed with the PR and the change it promotes. Prints nothing when
# every promotion PR is cleared.
promotion_pr_closers() {
  local rows pr change refs
  rows=$(promotion_prs) || return 1
  while IFS=$'\t' read -r pr change; do
    [ -n "$pr" ] || continue
    refs=$(closing_refs "$pr") || return 1
    [ -z "$refs" ] || printf '%s\n' "$refs" | awk -v p="Promotion PR #$pr ($change): " '{ print p $0 }'
  done <<< "$rows"
}
```

`item_id` looks only at issues in `$REPO`, comparing repository names case-insensitively as GitHub does, and at draft items once `SINGLE_REPO_BOARD=yes`. A pull request on the board never matches, even one titled with the change's identity, and neither does another repository's issue with the same title. Propose each write with the item's repository and number, as `board_items` prints them, such as `example-org/calendar#210`, so the maintainer approves the right item. When it finds no item or more than one, `set_spec_state` stops before writing. Report that as drift: no item means the change has none; more than one means duplicates, which the maintainer resolves before any write.

## Built-in workflows

GitHub Projects' built-in workflows write only the **Status** field. Spec state is a separate field, so no built-in workflow can set it. Never hold spec states in **Status**, and never rename **Status** to "Spec state": the workflows would then write spec states on events that don't define them, such as marking a change done when a pull request merges.

Writing only **Status** does not make them safe. Each one still changes a change's item without the maintainer's approval: it sets the item's **Status**, adds or archives the item, or closes the change's issue. Every board write needs approval. Turn off every built-in workflow and sync that can change a change's item, on the project that holds the changes, before adding any item ([Setup](#setup)). GitHub's defaults change over time, so check each one in the project's Workflows settings rather than trusting a default:

| Workflow | What it changes | Set to |
|----------|-----------------|--------|
| Item added to project | Sets **Status** on each item added | Off |
| Item reopened | Sets **Status** when a change's issue reopens | Off |
| Item closed | Sets **Status** when a change's issue closes, such as at canonization | Off |
| Pull request merged | Sets **Status** on pull request items, which never belong on this board | Off |
| Pull request linked to issue | Sets **Status** on the change's issue item when a pull request links the issue | Off |
| Code changes requested | Sets **Status** on pull request items | Off |
| Code review approved | Sets **Status** on pull request items | Off |
| Auto-close issue | Closes an issue when its item's **Status** reaches the trigger value, so moving a card closes the change's issue | Off |
| Auto-add to project | Adds matching issues and pull requests to the board | Off |
| Auto-add sub-issues to project | Adds an issue's sub-issues to the board when the issue is on it, so a change's issue can arrive through its parent | Off |
| Auto-archive items | Archives matching items | Off |
| Sync with issue status | Keeps an issue's status and its items' **Status** in step: closing the issue moves its card, and moving a card to a matching option can close or reopen the issue | Off |

Sync with issue status sits under Workflows, in the Statuses group, or in the **Status** field's settings.

GitHub can't exempt single items from these workflows: only Auto-add and Auto-archive take filters, and a filter still lets a matching change's item through. If the implementation workflow needs them, isolate it: give changes a project of their own with every workflow off, and run the delivery workflows on another project. A change's issue may also sit on that other project, but there Auto-close issue or Sync with issue status would close the issue when its card moves. Turn both off on every project that holds a change's issue, or keep the issue off that project. GitHub Actions and other automation must not write Spec state, or add, archive or close a change's item, either.

## Event moves

Each move follows [Board moves](board-mapping.md#board-moves). The evidence is what the agent checks before proposing the move:

| Event | Evidence | Spec state |
|-------|----------|-----------|
| The maintainer asks to track an idea | The idea in `docs/product/ideas/` on the default branch | Idea |
| The idea moves to shaping | `docs/product/shaping/{feature}--{change}/` on the default branch | Shaping |
| The promotion PR opens or reopens | `gh pr view <n> --repo "$REPO" --json state` says `OPEN`, and `closing_refs <n>` prints nothing | In review |
| The promotion PR closes without merging | `gh pr view <n> --repo "$REPO" --json state` says `CLOSED`; the change is still in `shaping/` | Shaping |
| The promotion PR merges | `gh pr view <n> --repo "$REPO" --json state` says `MERGED`; the change is in `features/{feature}/changes/{change}/` | Ratified |
| The Shipped entry lands | A `Shipped: {change}` entry in `features/{feature}/log.md` on the default branch | Shipped |
| The canonization PR merges | The change is in `features/{feature}/changes/archive/YYYY-MM-DD-{change}/` | Canonized |
| The drop lands | The change's directory is gone, and `features/log.md` has its `Dropped change` entry | Dropped |
| A promotion PR closes, and the change is dropped | The shaping directory is gone, and `features/log.md` has both the `Promotion PR closed without merging` entry, outcome Dropped, and the `Dropped change` entry | Dropped |

A promotion PR must not close the change's issue when it merges ([One item per change](board-mapping.md#one-item-per-change)). GitHub closes an issue on merge for a closing keyword in the PR body, for a closing keyword in a commit message that lands on the default branch, and for an issue linked in the PR's Development sidebar. `closing_refs <n>` reports all three. It reads the commits from the REST API, page by page, and stops if it read fewer than the pull request holds (the endpoint lists at most 250). Run it when the promotion PR opens or reopens, and run `closing_refs` again just before the maintainer merges, since commits and links can change in between. If `closing_refs` exits non-zero, the PR is not cleared, even when it printed nothing: report the failed read and propose no move. If it prints anything, ask the maintainer to fix it before merging: change the keyword to a plain reference in the body, reword the commit, or remove the issue from the Development sidebar. A squash merge writes a new commit message, edited in the merge dialog; it must hold no closing keyword either.

Then propose the write, and on approval run, for example:

```sh
set_spec_state shared-calendars/invite-expiry "Ratified"
```

## Correcting drift

Run a drift check when the maintainer asks, before a planning or review session, or whenever an item's Spec state looks wrong.

1. List the board:

   ```sh
   board_items
   ```

   If it exits non-zero, the board was not read in full: stop and report. Drift found in a partial listing would be wrong.

2. Derive each change's state from the repository: paths under `docs/product/ideas/`, `shaping/` and each feature's `changes/` and `changes/archive/`, the Shipped entries in each feature log, and the lineage log. List the open promotion PRs and the change each promotes:

   ```sh
   promotion_prs
   ```

   `gh pr list --json files` gives one path per renamed file, so it can't show a move from `shaping/` to `changes/`. `promotion_change` reads the pull request's files from the REST API instead (at `repos/$REPO/`, the repository named in [Setup](#setup), not whichever one the current directory belongs to), where a renamed file carries both `previous_filename` and `filename`, and counts a pull request as a promotion only when files leave `shaping/{feature}--{change}/` and arrive in `features/{feature}/changes/{change}/` for the same change. Those files leave `shaping/` because a promotion PR opens only once the change is in `shaping/` on the default branch ([ratification.md](ratification.md#1-prepare-the-promotion-pr)); a pull request that adds a change straight to `features/` shows no such move and is not detected. It stops if it read fewer files than the pull request's `changed_files`, since the files endpoint lists at most 3,000.

   Check that no promotion PR would close an issue:

   ```sh
   promotion_pr_closers
   ```

   Each line names the promotion PR, the change, and the closing reference; each `closes on merge` line gives the URL of the issue that would close. That issue may not be the one tracking the change: a closing reference can name any issue. A promotion PR must close none, so report every line as in [Event moves](#event-moves), naming the issue it would close. If `promotion_pr_closers` exits non-zero, a read failed: report which, and treat the PRs as not cleared.

3. Compare. Drift is any of: an item whose Spec state differs from the repository's state; a change with no item; an item that matches no change; a change with two items; a pull request on the board as a change's item.

4. Report each drift as a table (item with its repository and number, board value, repository value, evidence) and propose one write per row. Run no `gh project` write until the maintainer approves. Then apply the approved rows only:

   ```sh
   set_spec_state shared-calendars/decline-with-note "Ratified"
   ```

   To take a pull request off the board, after approval, delete its item; `board_items` prints the item ID:

   ```sh
   gh project item-delete "$PROJECT" --owner "$OWNER" --id <item-id>
   ```

5. List the board again and confirm each corrected item now matches the repository.

## Walkthrough

The example product is a shared calendar. Its board, project 7 owned by `example-org`, holds one item per change, all from the repository `example-org/calendar` (`OWNER=example-org`, `PROJECT=7`, `REPO=example-org/calendar`). The walkthrough follows the change `shared-calendars/invite-expiry`, tracked by issue #210 (invitation expiry), from idea to canonization, then a dropped change and a drift check. Before it starts, the board reads:

| Item | Content | Spec state |
|------|---------|-----------|
| `shared-calendars/decline-with-note` | Issue #198 (decline with a note) | Ratified |
| `shared-calendars/recurring-invitations` | Issue #201 (recurring invitations) | Ratified |

Each step names the evidence, the move the agent proposes, and the command it runs once the maintainer approves.

### Idea

The maintainer records `docs/product/ideas/invite-expiry.md` and asks to track it. The agent opens issue #210 titled `invite-expiry` with the maintainer's approval. Before adding it, the agent lists the projects that hold #210:

```sh
gh issue view 210 --repo example-org/calendar --json projectItems --jq '.projectItems[].title'
```

It prints nothing. The token can't read every project that could hold #210, so the empty listing proves nothing on its own: the agent asks, and the maintainer confirms that #210 is on no other project and has no parent issue. Every built-in workflow and Sync with issue status are already off on project 7, so the agent proposes adding the issue to the board at Idea:

```sh
gh project item-add 7 --owner example-org --url https://github.com/example-org/calendar/issues/210
set_spec_state invite-expiry "Idea"
```

### Shaping

The maintainer moves the idea to `docs/product/shaping/shared-calendars--invite-expiry/`, and that commit lands on the default branch. The item becomes a change: the agent proposes retitling issue #210 to `shared-calendars/invite-expiry` and moving it to Shaping.

```sh
gh issue edit 210 --title "shared-calendars/invite-expiry"
set_spec_state shared-calendars/invite-expiry "Shaping"
```

### In review

The promotion PR #214 (promote invite-expiry) opens. Its body and its commit say `Refs #210`, with no closing keyword. The agent checks the evidence:

```sh
gh pr view 214 --repo "$REPO" --json state --jq .state
closing_refs 214
```

The first prints `OPEN`; `closing_refs` prints nothing. The agent proposes In review, and once the maintainer approves:

```sh
set_spec_state shared-calendars/invite-expiry "In review"
```

### Promotion PR closed without merging

The maintainer closes the promotion PR, #214, without merging: the expiry window needs more work. The change is still in `shaping/`, so the agent proposes Shaping, and on approval runs:

```sh
set_spec_state shared-calendars/invite-expiry "Shaping"
```

The next commit to the default branch that touches `docs/product/` adds to `features/log.md`:

```markdown
## 2026-11-03

- **Promotion PR closed without merging:** shared-calendars/invite-expiry
  - Reason: The expiry window was undecided; organizers asked for a per-calendar setting.
  - PR: #214 (promotion PR for invitation expiry)
  - Outcome: Returned to shaping
```

### In review again

The maintainer reworks the change on the promotion PR's branch, adding a per-calendar expiry window, and reopens the original promotion PR:

```sh
gh pr reopen 214 --repo "$REPO"
```

The agent checks that #214 is open again and still closes nothing:

```sh
gh pr view 214 --repo "$REPO" --json state --jq .state
```

```text
OPEN
```

```sh
closing_refs 214
```

`closing_refs` prints nothing. The agent proposes moving the item back to In review, and once the maintainer approves:

```sh
set_spec_state shared-calendars/invite-expiry "In review"
```

### Ratified

Just before the merge, the agent runs `closing_refs 214` once more, and it prints nothing. Then #214 merges, and the change is in `features/shared-calendars/changes/invite-expiry/`. The agent proposes Ratified. Issue #210 stays open because #214 does not close it. On approval:

```sh
set_spec_state shared-calendars/invite-expiry "Ratified"
```

### Shipped

The project's ship signal is a release reaching all users. Release 2.4.0 does, with the implementation from PR #231 (build invitation expiry). Nothing moves yet: the repository still says Ratified. PR #236 (record invite-expiry shipped) adds the Shipped entry to `features/shared-calendars/log.md`:

```markdown
## 2026-11-24

- **Shipped:** invite-expiry
  - Change: invite-expiry
  - Ship signal: Release 2.4.0 reached all users.
  - Evidence: https://github.com/example-org/calendar/releases/tag/v2.4.0
```

Once #236 merges, the agent proposes Shipped, citing the entry, and once the maintainer approves:

```sh
set_spec_state shared-calendars/invite-expiry "Shipped"
```

Canonization is now due.

### Canonized

The canonization PR #240 (canonize invite-expiry) merges. The change is in `features/shared-calendars/changes/archive/2026-12-01-invite-expiry/`, and the feature log has its Canonized entry. The agent proposes Canonized, and closing issue #210, now that the change is done:

```sh
set_spec_state shared-calendars/invite-expiry "Canonized"
gh issue close 210 --reason completed
```

### Dropped

The maintainer withdraws `shared-calendars/recurring-invitations` while it is Ratified. PR #244 (drop recurring-invitations) deletes `features/shared-calendars/changes/recurring-invitations/` and adds its `Dropped change` entry to `features/log.md`. Once #244 merges, the agent proposes Dropped and closing issue #201 as not planned:

```sh
set_spec_state shared-calendars/recurring-invitations "Dropped"
gh issue close 201 --reason "not planned"
```

### Drift

A teammate drags `shared-calendars/decline-with-note` to Shipped after its implementation PR merges. The drift check finds no Shipped entry for `decline-with-note` in the feature log, so the repository says Ratified. The agent reports:

| Item | Board | Repository | Evidence |
|------|-------|------------|----------|
| `shared-calendars/decline-with-note` (`example-org/calendar#198`) | Shipped | Ratified | `features/shared-calendars/changes/decline-with-note/`; no `Shipped: decline-with-note` entry in `features/shared-calendars/log.md` |

It proposes setting the item back to Ratified, and asks whether the project's ship signal has fired. If it has, recording the Shipped entry is repository work, through the Ship Signal and Canonization workflow; the item moves to Shipped once that entry lands. The maintainer approves the correction:

```sh
set_spec_state shared-calendars/decline-with-note "Ratified"
```

The board now reads:

| Item | Content | Spec state |
|------|---------|-----------|
| `shared-calendars/decline-with-note` | Issue #198 (decline with a note) | Ratified |
| `shared-calendars/recurring-invitations` | Issue #201 (recurring invitations) | Dropped |
| `shared-calendars/invite-expiry` | Issue #210 (invitation expiry) | Canonized |
