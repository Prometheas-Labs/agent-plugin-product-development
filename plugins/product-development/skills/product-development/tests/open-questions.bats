#!/usr/bin/env bats

# Tests for open questions: the reference, the PRD and TRD table columns,
# the check points named in the workflows, and scripts/open-questions.py,
# which generates the index in docs/product/open-questions.md and runs the
# check points.

SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../../.." && pwd)"
OQ="$SCRIPT_DIR/scripts/open-questions.py"
REF="$SCRIPT_DIR/references/open-questions.md"
FIXTURE="$SCRIPT_DIR/tests/fixtures/open-questions/bundle"
HEADER='| ID | Question | Blocking level | Blocks | Resolution | Deferred to | Approval |'

setup() {
  WORK="$(mktemp -d)"
  cp -R "$FIXTURE" "$WORK/product"
  B="$WORK/product"
  INVITE="shaping/shared-calendars--invite-expiry/PRD.md"
  EXTEND="shaping/shared-calendars--extend-invitations/shaping.md"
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

# Prints the generated index block of the register.
index_block() {
  sed -n '/open-questions index: begin/,/open-questions index: end/p' "$B/open-questions.md"
}

# Prints the index row for one question link, such as "$INVITE#oq-1".
index_row() {
  index_block | grep -F "[$1]($1)"
}

# Fails unless every relative link in the generated index resolves from the
# register's location, including its question anchor.
assert_index_links_resolve() {
  local href path frag count=0
  while IFS= read -r href; do
    case "$href" in *://*) continue ;; esac
    path="${href%%#*}"
    frag=""
    [[ "$href" == *"#"* ]] && frag="${href#*#}"
    [ -f "$B/$path" ] || { echo "index link $href: no such file" >&2; return 1; }
    if [[ "$frag" == oq-* ]]; then
      grep -qF "<a name=\"$frag\"></a>" "$B/$path" || { echo "index link $href: no such anchor" >&2; return 1; }
    fi
    count=$((count + 1))
  done < <(index_block | grep -oE '\]\([^)]+\)' | sed -E 's/^\]\((.*)\)$/\1/')
  [ "$count" -gt 0 ] || { echo "no index links found" >&2; return 1; }
}

# --- The reference ---

@test "the reference defines the four blocking levels with their check points" {
  [ -f "$REF" ]
  local text
  text=$(joined "$REF")
  grep -qE '^\| `design` \| Ratification of the change \| When the promotion PR is prepared, and again just before it merges \|' "$REF"
  grep -qE '^\| `implementation` \| Sending the handoff \| Before the handoff is sent \|' "$REF"
  grep -qE '^\| `release` \| The ship decision, or a step in the delivery plan \| Before the ship signal fires, by whoever fires it\.' "$REF"
  grep -qE '^\| `none yet` \| Nothing yet \| Must be classified before the change.s next check \|' "$REF"
  grep -q "When merging the implementation PR is the ship signal, the implementation workflow checks before that merge" <<< "$text"
}

@test "the reference lists the resolution methods and the measurement rule" {
  local text
  text=$(joined "$REF")
  for method in research spike "maintainer decision" "measurement after shipping"; do
    grep -q "\`$method\`" "$REF" || { echo "missing resolution $method" >&2; return 1; }
  done
  grep -q "A question answered by measurement after shipping can't block that same ship decision" <<< "$text"
}

@test "the reference defines IDs with HTML anchors, applicability, deferral and homes" {
  local text
  text=$(joined "$REF")
  grep -q '`OQ-3`' "$REF"
  grep -qF '<a name="oq-3"></a>' "$REF"
  grep -q "a table row creates no link target on its own" <<< "$text"
  grep -qF '`<document path>#oq-3`' "$REF"
  grep -q "the next never-issued number in its document" <<< "$text"
  grep -q "Git history" <<< "$text"
  grep -q "A product-wide release question blocks only the targets it names" <<< "$text"
  grep -q "An approved deferral satisfies the current check" <<< "$text"
  grep -q "The target gets its own row that links back to the original" <<< "$text"
  grep -q '`docs/product/open-questions.md`' "$REF"
  grep -q "type \`open-questions\`" <<< "$text"
  grep -q "so it has exactly one home" <<< "$text"
  grep -qF "$HEADER" "$REF"
}

@test "the reference has a worked example from creation through deferral to the answer" {
  local example
  example=$(sed -n '/^## Worked example/,/^## [^W]/p' "$REF")
  [ -n "$example" ]
  grep -q "Created" <<< "$example"
  grep -q "Deferred" <<< "$example"
  grep -q "Canonized" <<< "$example"
  grep -q "Answered" <<< "$example"
  # The archived row keeps its original destination and links the answer's
  # one home, the follow-up change's PRD.
  grep -qF "| extend-invitations OQ-1; answered in [extend-invitations PRD, FR-04](../../../../../shaping/shared-calendars--extend-invitations/PRD.md) |" <<< "$example"
  refute_grep -q "log.md#" <<< "$example"
  grep -q "scripts/open-questions.py" <<< "$example"
}

@test "a research note is immutable, so a question about its evidence lives elsewhere" {
  local homes agents
  homes=$(sed -n '/^## Homes/,/^## /p' "$REF" | tr -s '\n ' '  ')
  grep -qi "research notes are the exception" <<< "$homes"
  grep -q "never in the note" <<< "$homes"
  agents=$(tr -s '\n ' '  ' < "$SCRIPT_DIR/templates/AGENTS.md.tmpl")
  grep -q "research note" <<< "$agents"
  grep -q "never in the note" <<< "$agents"
}

@test "an answer has one home, and links to it follow the document when it moves" {
  local homes
  homes=$(sed -n '/^## Homes/,/^## /p' "$REF" | tr -s '\n ' '  ')
  grep -q "only when no change record holds it" <<< "$homes"
  grep -q "keeps the original destination" <<< "$homes"
  refute_grep -q "never moves" <<< "$homes"
  grep -q "a feature merge can delete a feature bundle" <<< "$homes"
  grep -q "lineage-log entry" <<< "$homes"
  # Every row in an answered deferral chain goes, not only the first and last.
  grep -q "every row deferred to it, directly or through other rows" <<< "$homes"
  # A dropped settling change falls back to the lineage log like a merge.
  grep -q "the change that settled it is dropped and its PRD deleted" <<< "$homes"
}

@test "SKILL.md links the reference and lists the script and the register template" {
  grep -qF '](references/open-questions.md)' "$SCRIPT_DIR/SKILL.md"
  grep -qF '"<skill-dir>/scripts/open-questions.py"' "$SCRIPT_DIR/SKILL.md"
  # The setup guide lists the template each scaffold file renders from.
  grep -q '^| `docs/product/open-questions.md` | .* | `templates/open-questions.md.tmpl`' "$SCRIPT_DIR/references/initialization.md"
}

@test "the PRD and TRD templates' open-questions tables carry the register columns" {
  local req="$SCRIPT_DIR/references/requirements.md" prd trd
  prd=$(sed -n '/^## PRD Structure/,/^## TRD Structure/p' "$req")
  trd=$(sed -n '/^## TRD Structure/,/^## Quality Criteria/p' "$req")
  grep -q "Open Questions" <<< "$prd"
  grep -q "Open Questions" <<< "$trd"
  grep -qF "$HEADER" "$req"
  grep -q "references/open-questions.md" <<< "$prd"
  grep -q "references/open-questions.md" <<< "$trd"
}

@test "ratification, handoff and ship guidance each name the level they check" {
  local skill="$SCRIPT_DIR/SKILL.md" promotion planning
  promotion=$(grep '^| Promotion |' "$skill")
  planning=$(grep '^| Handoff |' "$skill")
  [ -n "$promotion" ] && [ -n "$planning" ]
  grep -q "design-level" <<< "$promotion"
  grep -q "implementation-level" <<< "$planning"
  grep -q "handoff" <<< "$planning"
  grep -q "design-level" "$SCRIPT_DIR/templates/AGENTS.md.tmpl"
  grep -q "release-level" "$SCRIPT_DIR/templates/AGENTS.md.tmpl"
  grep -q "design-level" "$SCRIPT_DIR/references/changes-and-deltas.md"
  grep -q "release-level" "$SCRIPT_DIR/references/changes-and-deltas.md"
}

@test "the release check is a pre-ship entry point; the ship signal triggers only recording and canonization" {
  local skill="$SCRIPT_DIR/SKILL.md" release ship
  release=$(grep '^| Release Check |' "$skill")
  ship=$(grep '^| Ship Signal and Canonization |' "$skill")
  [ -n "$release" ] && [ -n "$ship" ]
  grep -q '^| Release Check | About to fire the ship signal' <<< "$release"
  grep -q "release-level" <<< "$release"
  grep -qF 'open-questions.py" blocking' <<< "$release"
  grep -q '^| Release Check | [^|]* | Do not fire the ship signal until' <<< "$release"
  grep -q "^| Ship Signal and Canonization | Ship signal fired for a ratified change" <<< "$ship"
  refute_grep -qi "before the ship signal fires" <<< "$ship"
  refute_grep -q "release-level" <<< "$ship"
  grep -qE '^\| Release Check \| About to fire the ship signal for a ratified change[,.]' "$skill"
}

@test "the release check also runs before a delivery-plan step, by the step's path and anchor" {
  local skill="$SCRIPT_DIR/SKILL.md" release
  release=$(grep '^| Release Check |' "$skill")
  grep -q "delivery-plan step" <<< "$release"
  grep -qF 'python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product roadmap.md#broader-rollout --level release' <<< "$release"
  grep -q "run both checks" <<< "$release"
  # The step's check also lists the questions that block the whole delivery plan.
  grep -q "lists the delivery plan's own \`this document\` questions as well as the questions that name that step" <<< "$(joined "$REF")"
  grep -q "blocks every step in it" <<< "$(joined "$REF")"
  grep -qE '^\| Release Check \| [^|]*or to execute a step in the delivery plan\. \|' "$skill"
  grep -q "A step in the delivery plan is checked before the step is executed" <<< "$(joined "$REF")"
}

@test "the skill description triggers on the pre-ship Release Check" {
  sed -n '2,/^---$/p' "$SCRIPT_DIR/SKILL.md" | grep -q '^description: .*run the pre-ship Release Check'
}

@test "the skill description triggers on executing a delivery-plan step" {
  sed -n '2,/^---$/p' "$SCRIPT_DIR/SKILL.md" | grep -q '^description: .*execute a delivery-plan step (for example a rollout)'
}

@test "IDs are allocated from history that follows the document across moves" {
  local text
  text=$(joined "$REF")
  grep -qF '`git log --follow -p -- <document>`' <<< "$text"
  grep -q "moved but the move is not yet committed, also check the history of its prior path" <<< "$text"
}

@test "docs/development.md lists this suite" {
  grep -qF "nix develop -c bats plugins/product-development/skills/product-development/tests/open-questions.bats" "$REPO_ROOT/docs/development.md"
}

# --- Index generator ---

@test "lists an open question with its ID, blocking level and link" {
  run "$OQ" index "$B"
  [ "$status" -eq 0 ]
  local row
  row=$(index_row "$INVITE#oq-1")
  grep -qF "| design |" <<< "$row"
  grep -qF "| shared-calendars/invite-expiry |" <<< "$row"
  grep -qF "Is 14 days the right expiry period for every calendar?" <<< "$row"
  grep -qF "| — |" <<< "$row"
}

@test "lists a deferred question with its target, and the target's own row" {
  run "$OQ" index "$B"
  [ "$status" -eq 0 ]
  local row
  row=$(index_row "$INVITE#oq-2")
  grep -qF "[$EXTEND#oq-1]($EXTEND#oq-1)" <<< "$row"
  index_row "$EXTEND#oq-1" | grep -qF "| design | shared-calendars/extend-invitations |"
}

@test "an answered question drops out at the next regeneration" {
  run "$OQ" index "$B"
  [ "$status" -eq 0 ]
  index_row "$INVITE#oq-1"

  # The maintainer answers OQ-1; the answer goes into the PRD's requirements.
  sed -i.bak '/name="oq-1"/d' "$B/$INVITE" && rm "$B/$INVITE.bak"
  run "$OQ" index "$B"
  [ "$status" -eq 0 ]
  refute_grep -qF "$INVITE#oq-1" "$B/open-questions.md"
  index_row "$INVITE#oq-2"
}

@test "links inside question text resolve from the register" {
  run "$OQ" index "$B"
  [ "$status" -eq 0 ]
  index_row "$EXTEND#oq-1" | grep -qF "Deferred from [invite-expiry OQ-2]($INVITE#oq-2)."
  refute_grep -qF '](../' "$B/open-questions.md"
  assert_index_links_resolve
  run "$OQ" check "$B"
  [ "$status" -eq 0 ]
}

@test "a question whose text links to a missing file is refused" {
  expect_refused '| <a name="oq-1"></a>OQ-1 | Does [the notes study](../../research/notes.md) cover edits? | design | this change | research | — | — |' \
    "research/notes.md does not resolve"
}

@test "a second regeneration adds no duplicates" {
  run "$OQ" index "$B"
  [ "$status" -eq 0 ]
  cp "$B/open-questions.md" "$WORK/first.md"
  run "$OQ" index "$B"
  [ "$status" -eq 0 ]
  cmp "$WORK/first.md" "$B/open-questions.md"
  [ "$(grep -cF "[$INVITE#oq-1]" "$B/open-questions.md")" -eq 1 ]
  [ "$(grep -c "open-questions index: begin" "$B/open-questions.md")" -eq 1 ]
  run "$OQ" check "$B"
  [ "$status" -eq 0 ]
}

@test "a link still resolves after its document moves" {
  # Promotion moves invite-expiry from shaping/ into its feature bundle.
  local moved="features/shared-calendars/changes/invite-expiry/PRD.md"
  mkdir -p "$B/features/shared-calendars/changes"
  mv "$B/shaping/shared-calendars--invite-expiry" "$B/features/shared-calendars/changes/invite-expiry"

  # Links not yet updated are caught, and nothing is written.
  cp "$B/open-questions.md" "$WORK/before.md"
  run "$OQ" index "$B"
  [ "$status" -eq 1 ]
  [[ "$output" == *"$EXTEND"*"PRD.md#oq-2"*"does not resolve"* ]]
  [[ "$output" == *"$moved"*"shaping.md#oq-1"*"does not resolve"* ]]
  cmp "$WORK/before.md" "$B/open-questions.md"

  # The promotion PR updates them like any other link in the bundle.
  sed -i.bak 's#(\.\./shared-calendars--invite-expiry/PRD\.md#(../../features/shared-calendars/changes/invite-expiry/PRD.md#' "$B/$EXTEND"
  sed -i.bak 's#(\.\./shared-calendars--extend-invitations/shaping\.md#(../../../../shaping/shared-calendars--extend-invitations/shaping.md#' "$B/$moved"
  rm "$B/$EXTEND.bak" "$B/$moved.bak"
  run "$OQ" index "$B"
  [ "$status" -eq 0 ]
  index_row "$moved#oq-1" | grep -qF "| shared-calendars/invite-expiry |"
  refute_grep -qF "$INVITE" "$B/open-questions.md"
  index_row "$EXTEND#oq-1" | grep -qF "Deferred from [invite-expiry OQ-2]($moved#oq-2)."
  assert_index_links_resolve
  grep -qF '<a name="oq-1"></a>OQ-1' "$B/$moved"
  run "$OQ" check "$B"
  [ "$status" -eq 0 ]
}

@test "the worked example's links survive promotion, canonization and the answer" {
  local moved="features/shared-calendars/changes/invite-expiry/PRD.md"
  local archived="features/shared-calendars/changes/archive/2026-12-02-invite-expiry/PRD.md"

  # 2. Promotion, with OQ-1 answered first.
  sed -i.bak '/name="oq-1"/d' "$B/$INVITE" && rm "$B/$INVITE.bak"
  mkdir -p "$B/features/shared-calendars/changes"
  mv "$B/shaping/shared-calendars--invite-expiry" "$B/features/shared-calendars/changes/invite-expiry"
  sed -i.bak 's#(\.\./shared-calendars--invite-expiry/PRD\.md#(../../features/shared-calendars/changes/invite-expiry/PRD.md#' "$B/$EXTEND"
  sed -i.bak 's#(\.\./shared-calendars--extend-invitations/shaping\.md#(../../../../shaping/shared-calendars--extend-invitations/shaping.md#' "$B/$moved"
  rm "$B/$EXTEND.bak" "$B/$moved.bak"
  run "$OQ" index "$B"
  [ "$status" -eq 0 ]

  # 3. Canonization archives the change: both links move again, and the
  # archived row's link is checked like any other.
  mv "$B/features/shared-calendars/changes/invite-expiry" "$B/features/shared-calendars/changes/archive/2026-12-02-invite-expiry"
  run "$OQ" index "$B"
  [ "$status" -eq 1 ]
  [[ "$output" == *"$EXTEND"*"invite-expiry/PRD.md#oq-2 does not resolve"* ]]
  [[ "$output" == *"$archived"*"shaping.md#oq-1 does not resolve"* ]]
  sed -i.bak 's#changes/invite-expiry/PRD\.md#changes/archive/2026-12-02-invite-expiry/PRD.md#' "$B/$EXTEND"
  sed -i.bak 's#(\.\./\.\./\.\./\.\./shaping/#(../../../../../shaping/#' "$B/$archived"
  rm "$B/$EXTEND.bak" "$B/$archived.bak"
  run "$OQ" index "$B"
  [ "$status" -eq 0 ]
  refute_grep -q "changes/archive" <(index_block | grep -vF "Deferred from")
  index_row "$EXTEND#oq-1" | grep -qF "Deferred from [invite-expiry OQ-2]($archived#oq-2)."
  assert_index_links_resolve

  # 4. The answer removes the target row; the archived row would point at a
  # removed anchor until it keeps the destination as text and links the
  # answer's one home, the follow-up change's PRD.
  sed -i.bak '/name="oq-1"/d' "$B/$EXTEND" && rm "$B/$EXTEND.bak"
  run "$OQ" index "$B"
  [ "$status" -eq 1 ]
  [[ "$output" == *"$archived"*"shaping.md#oq-1 does not resolve"* ]]
  printf '%s\n' '# PRD: extend expired invitations' '' '| ID | Requirement |' '|----|-------------|' \
    '| FR-04 | An organizer can extend an expired invitation once, by 7 days. |' \
    > "$B/shaping/shared-calendars--extend-invitations/PRD.md"
  sed -i.bak 's#\[extend-invitations OQ-1\]([^)]*)#extend-invitations OQ-1; answered in [extend-invitations PRD, FR-04](../../../../../shaping/shared-calendars--extend-invitations/PRD.md)#' "$B/$archived"
  rm "$B/$archived.bak"
  local home
  home=$(grep -oE 'answered in \[[^]]*\]\([^)]*\)' "$B/$archived" | sed -E 's/.*\]\((.*)\)/\1/')
  [ -f "$B/$(dirname "$archived")/$home" ]
  run "$OQ" index "$B"
  [ "$status" -eq 0 ]
  refute_grep -qF "invite-expiry/PRD.md" "$B/open-questions.md"
  refute_grep -qF "$EXTEND" "$B/open-questions.md"
  run "$OQ" check "$B"
  [ "$status" -eq 0 ]
}

@test "reference-style question links are checked, count as back-links and render inline" {
  sed -i.bak 's#\[invite-expiry OQ-2\](\.\./shared-calendars--invite-expiry/PRD\.md\#oq-2)#[invite-expiry OQ-2][oq-2]#' "$B/$EXTEND"
  printf '\n%s\n' '[oq-2]: ../shared-calendars--invite-expiry/PRD.md#oq-2' >> "$B/$EXTEND"
  sed -i.bak 's#\[extend-invitations OQ-1\](\.\./shared-calendars--extend-invitations/shaping\.md\#oq-1)#[extend-invitations OQ-1][target]#' "$B/$INVITE"
  printf '\n%s\n' '[target]: ../shared-calendars--extend-invitations/shaping.md#oq-1' >> "$B/$INVITE"
  rm "$B/$EXTEND.bak" "$B/$INVITE.bak"
  grep -qF '[invite-expiry OQ-2][oq-2]' "$B/$EXTEND"
  run "$OQ" index "$B"
  [ "$status" -eq 0 ]
  index_row "$EXTEND#oq-1" | grep -qF "Deferred from [invite-expiry OQ-2]($INVITE#oq-2)."
  index_row "$INVITE#oq-2" | grep -qF "[$EXTEND#oq-1]($EXTEND#oq-1)"
  assert_index_links_resolve

  # A move that misses the definitions is caught.
  mkdir -p "$B/features/shared-calendars/changes"
  mv "$B/shaping/shared-calendars--invite-expiry" "$B/features/shared-calendars/changes/invite-expiry"
  run "$OQ" check "$B"
  [ "$status" -eq 1 ]
  [[ "$output" == *"$EXTEND"*"invite-expiry/PRD.md#oq-2 does not resolve"* ]]
  [[ "$output" == *"features/shared-calendars/changes/invite-expiry/PRD.md"*"shaping.md#oq-1 does not resolve"* ]]
}

@test "titled question links are checked, count as back-links and render with their titles" {
  sed -i.bak 's@\[invite-expiry OQ-2\](\.\./shared-calendars--invite-expiry/PRD\.md#oq-2)@[invite-expiry OQ-2](../shared-calendars--invite-expiry/PRD.md#oq-2 "Expiry")@' "$B/$EXTEND"
  sed -i.bak 's@\[extend-invitations OQ-1\](\.\./shared-calendars--extend-invitations/shaping\.md#oq-1)@[extend-invitations OQ-1](../shared-calendars--extend-invitations/shaping.md#oq-1 "Extension")@' "$B/$INVITE"
  rm "$B/$EXTEND.bak" "$B/$INVITE.bak"
  run "$OQ" index "$B"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  index_row "$EXTEND#oq-1" | grep -qF "Deferred from [invite-expiry OQ-2]($INVITE#oq-2 \"Expiry\")."
  index_row "$INVITE#oq-2" | grep -qF "[$EXTEND#oq-1]($EXTEND#oq-1)"

  # A titled link to a missing question anchor is caught in any document.
  printf '\n%s\n' 'See [OQ-9](PRD.md#oq-9 "Missing question").' >> "$B/shaping/shared-calendars--decline-with-note/PRD.md"
  run "$OQ" check "$B"
  [ "$status" -eq 1 ]
  [[ "$output" == *"decline-with-note/PRD.md:"*"PRD.md#oq-9 does not resolve"* ]]
}

@test "a question whose text links to a missing heading is refused from the index" {
  mkdir -p "$B/features/shared-calendars"
  printf '%s\n' '# Feature log' '' '## 2027-01-02' '' '- **Decision:** notes stay private' > "$B/features/shared-calendars/log.md"
  expect_refused '| <a name="oq-1"></a>OQ-1 | Does [the decision](../../features/shared-calendars/log.md#2027-01-01) cover edits? | design | this change | research | — | — |' \
    "log.md#2027-01-01 does not resolve"

  sed -i.bak 's@log.md#2027-01-01@log.md#2027-01-02@' "$B/shaping/shared-calendars--decline-with-note/PRD.md"
  rm "$B/shaping/shared-calendars--decline-with-note/PRD.md.bak"
  run "$OQ" index "$B"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  assert_index_links_resolve
}

@test "a release check on a delivery-plan step lists the questions that name the step" {
  run "$OQ" blocking "$B" roadmap.md#invitation-extension --level release
  [ "$status" -eq 1 ]
  [[ "$output" == *"open-questions.md#oq-2  release"* ]]
  [[ "$output" != *"open-questions.md#oq-1"* ]]

  run "$OQ" blocking "$B" roadmap.md#broader-rollout --level release
  [ "$status" -eq 0 ]
  [[ "$output" == *"No open question holds roadmap.md#broader-rollout"* ]]
}

@test "a release check on a delivery-plan step also lists the plan's questions that block the whole plan" {
  cat > "$B/roadmap.md" <<'MD'
# Delivery plan

## Invitation extension

Organizers extend an expired invitation.

## Broader rollout

Every calendar, once invite expiry is live.

## Open Questions

| ID | Question | Blocking level | Blocks | Resolution | Deferred to | Approval |
|----|----------|----------------|--------|------------|-------------|----------|
| <a name="oq-1"></a>OQ-1 | Does every region allow the expiry notice wording? | release | this document | research | — | — |
| <a name="oq-2"></a>OQ-2 | Which regions go first? | release | [Rollout plan](roadmap.md) | maintainer decision | — | — |
MD
  run "$OQ" blocking "$B" roadmap.md#broader-rollout --level release
  [ "$status" -eq 1 ]
  [[ "$output" == *"roadmap.md#oq-1  release"* ]]
  [[ "$output" == *"roadmap.md#oq-2  release"* ]]

  # A whole-document question holds only steps of its own document.
  run "$OQ" blocking "$B" shared-calendars/invite-expiry --level release
  [[ "$output" != *"roadmap.md#oq-"* ]]
}

@test "a Blocks target naming a delivery-plan step resolves to its heading" {
  run "$OQ" index "$B"
  [ "$status" -eq 0 ] || { echo "status $status: $output" >&2; return 1; }
  # A linked target resolves from its own document, like any link.
  sed -i.bak 's#| this change | maintainer decision |#| this change, [Broader rollout](../../roadmap.md\#broader-rollout) | maintainer decision |#' "$B/$INVITE"
  rm "$B/$INVITE.bak"
  grep -qF '(../../roadmap.md#broader-rollout)' "$B/$INVITE"
  run "$OQ" index "$B"
  [ "$status" -eq 0 ] || { echo "status $status: $output" >&2; return 1; }
  run "$OQ" blocking "$B" roadmap.md#broader-rollout --level release
  [ "$status" -eq 1 ]
  [[ "$output" == *"$INVITE#oq-"* ]]
}

@test "renaming a delivery-plan step's heading without updating its Blocks cells fails every command" {
  run "$OQ" index "$B"
  [ "$status" -eq 0 ] || { echo "status $status: $output" >&2; return 1; }
  sed -i.bak 's/^## Invitation extension$/## Extend expired invitations/' "$B/roadmap.md"
  rm "$B/roadmap.md.bak"
  local command
  for command in check index; do
    run "$OQ" "$command" "$B"
    [ "$status" -eq 1 ] || { echo "$command: status $status: $output" >&2; return 1; }
    [[ "$output" == *"open-questions.md:"*"OQ-2"*"roadmap.md#invitation-extension"*"does not resolve"* ]]
  done
  # The block is not silently cleared: the check point fails instead of passing.
  run "$OQ" blocking "$B" roadmap.md#extend-expired-invitations --level release
  [ "$status" -eq 1 ]
  [[ "$output" == *"roadmap.md#invitation-extension"*"does not resolve"* ]]
  # Updating the Blocks cell in the same change makes the check pass again.
  sed -i.bak 's/roadmap.md#invitation-extension/roadmap.md#extend-expired-invitations/' "$B/open-questions.md"
  rm "$B/open-questions.md.bak"
  run "$OQ" index "$B"
  [ "$status" -eq 0 ] || { echo "status $status: $output" >&2; return 1; }
  run "$OQ" blocking "$B" roadmap.md#extend-expired-invitations --level release
  [ "$status" -eq 1 ]
  [[ "$output" == *"open-questions.md#oq-2  release"* ]]
}

@test "a Blocks target matches GitHub's anchor for a heading with inline formatting" {
  # GitHub drops emphasis markers and link targets from heading anchors, and
  # keeps underscores inside words.
  sed -i.bak 's/^## Invitation extension$/## Extend _expired_ invitations, per [policy](https:\/\/example.com\/policy) and invite_ttl/' "$B/roadmap.md"
  sed -i.bak 's/roadmap.md#invitation-extension/roadmap.md#extend-expired-invitations-per-policy-and-invite_ttl/' "$B/open-questions.md"
  rm "$B/roadmap.md.bak" "$B/open-questions.md.bak"
  run "$OQ" index "$B"
  [ "$status" -eq 0 ] || { echo "status $status: $output" >&2; return 1; }
  run "$OQ" check "$B"
  [ "$status" -eq 0 ] || { echo "status $status: $output" >&2; return 1; }
  run "$OQ" blocking "$B" roadmap.md#extend-expired-invitations-per-policy-and-invite_ttl --level release
  [ "$status" -eq 1 ]
  [[ "$output" == *"open-questions.md#oq-2  release"* ]]
}

@test "a Blocks target matches GitHub's anchor for a heading with inline code" {
  # GitHub keeps a code span's text as written: angle brackets and underscores
  # inside code are not HTML tags or emphasis.
  sed -i.bak 's/^## Invitation extension$/## Call `__init__` with `Promise<Result>` and _care_/' "$B/roadmap.md"
  sed -i.bak 's/roadmap.md#invitation-extension/roadmap.md#call-__init__-with-promiseresult-and-care/' "$B/open-questions.md"
  rm "$B/roadmap.md.bak" "$B/open-questions.md.bak"
  run "$OQ" index "$B"
  [ "$status" -eq 0 ] || { echo "status $status: $output" >&2; return 1; }
  run "$OQ" check "$B"
  [ "$status" -eq 0 ] || { echo "status $status: $output" >&2; return 1; }
  run "$OQ" blocking "$B" roadmap.md#call-__init__-with-promiseresult-and-care --level release
  [ "$status" -eq 1 ]
  [[ "$output" == *"open-questions.md#oq-2  release"* ]]
}

@test "a Blocks target naming a missing document fails the check" {
  sed -i.bak 's/| roadmap.md#invitation-extension |/| rollout-plan.md#invitation-extension |/' "$B/open-questions.md"
  rm "$B/open-questions.md.bak"
  run "$OQ" check "$B"
  [ "$status" -eq 1 ]
  [[ "$output" == *"OQ-2"*"rollout-plan.md#invitation-extension"*"does not resolve"* ]]
}

@test "a blocking check on a step that does not exist fails instead of passing" {
  run "$OQ" blocking "$B" roadmap.md#no-such-step --level release
  [ "$status" -eq 1 ]
  [[ "$output" == *"roadmap.md#no-such-step"*"does not resolve"* ]]
}

@test "the reference says a renamed heading updates its Blocks cells in the same PR" {
  local text
  text=$(joined "$REF")
  grep -q "Renaming a heading that a Blocks cell names, or moving its document, updates those Blocks cells in the same PR" <<< "$text"
  grep -q "a Blocks target that names a document or a step that does not resolve" <<< "$text"
}

@test "a question table with or without outer pipes holds its change" {
  local form
  for form in 's/^//' 's/^|//; s/|$//' 's/^|//'; do
    rm -rf "$B"
    cp -R "$FIXTURE" "$B"
    sed -i.bak "/^|/{ $form; }" "$B/$INVITE" && rm "$B/$INVITE.bak"
    run "$OQ" blocking "$B" shared-calendars/invite-expiry --level design
    [ "$status" -eq 1 ] || { echo "form $form: status $status: $output" >&2; return 1; }
    [[ "$output" == *"$INVITE#oq-1  design"* ]] || { echo "form $form: $output" >&2; return 1; }
    run "$OQ" index "$B"
    [ "$status" -eq 0 ]
    index_row "$INVITE#oq-1"
    index_row "$INVITE#oq-2" | grep -qF "[$EXTEND#oq-1]($EXTEND#oq-1)"
  done
}

@test "a line with a pipe that is not followed by a delimiter row is not a table" {
  printf '\n%s\n%s\n' 'Pick a | b for OQ-7 later.' 'Nothing else here.' >> "$B/$INVITE"
  run "$OQ" index "$B"
  [ "$status" -eq 0 ]
}

@test "a table ends at a blockquote, heading, list item or code fence right after it" {
  local line
  for line in '> Compare A | B' '# Compare A | B' '- Compare A | B' '* Compare A | B' '+ Compare A | B' '1. Compare A | B' '2) Compare A | B' '```text | B'; do
    rm -rf "$B"
    cp -R "$FIXTURE" "$B"
    printf '%s\n' "$line" '```' >> "$B/$INVITE"
    run "$OQ" index "$B"
    [ "$status" -eq 0 ] || { echo "line $line: $output" >&2; return 1; }
    index_row "$INVITE#oq-2"
  done
}

@test "a product-wide release question blocks only its named target" {
  run "$OQ" index "$B"
  [ "$status" -eq 0 ]
  index_row "open-questions.md#oq-1" | grep -qF "| release | shared-calendars/invite-expiry |"

  run "$OQ" blocking "$B" shared-calendars/invite-expiry --level release
  [ "$status" -eq 1 ]
  [[ "$output" == *"open-questions.md#oq-1"* ]]
  [[ "$output" != *"open-questions.md#oq-2"* ]]

  run "$OQ" blocking "$B" shared-calendars/decline-with-note --level release
  [ "$status" -eq 0 ]
  [[ "$output" != *"open-questions.md#oq-1"* ]]
}

@test "a check holds on open questions at its level or earlier, never on approved deferrals" {
  run "$OQ" blocking "$B" shared-calendars/invite-expiry --level design
  [ "$status" -eq 1 ]
  [[ "$output" == *"$INVITE#oq-1"* ]]
  [[ "$output" != *"$INVITE#oq-2"* ]]
  [[ "$output" != *"open-questions.md#oq-1"* ]]

  # Checks are cumulative: the open design question also holds the handoff.
  run "$OQ" blocking "$B" shared-calendars/invite-expiry --level implementation
  [ "$status" -eq 1 ]
  [[ "$output" == *"$INVITE#oq-1  design"* ]]

  # A later-level question does not hold an earlier check.
  sed -i.bak 's#| Is 14 days the right expiry period for every calendar? | design |#| Is 14 days the right expiry period for every calendar? | implementation |#' "$B/$INVITE" && rm "$B/$INVITE.bak"
  run "$OQ" blocking "$B" shared-calendars/invite-expiry --level design
  [ "$status" -eq 0 ]
  run "$OQ" blocking "$B" shared-calendars/invite-expiry --level implementation
  [ "$status" -eq 1 ]
  [[ "$output" == *"$INVITE#oq-1  implementation"* ]]

  sed -i.bak '/name="oq-1"/d' "$B/$INVITE" && rm "$B/$INVITE.bak"
  run "$OQ" blocking "$B" shared-calendars/invite-expiry --level implementation
  [ "$status" -eq 0 ]

  # The release check still holds on the product-wide question.
  run "$OQ" blocking "$B" shared-calendars/invite-expiry --level release
  [ "$status" -eq 1 ]
}

@test "an unclassified question holds every check on its target" {
  printf '%s\n' '| <a name="oq-3"></a>OQ-3 | Do declined invitations count toward the invite limit? | none yet | this change | research | — | — |' \
    >> "$B/shaping/shared-calendars--decline-with-note/PRD.md"
  run "$OQ" blocking "$B" shared-calendars/decline-with-note --level design
  [ "$status" -eq 1 ]
  [[ "$output" == *"decline-with-note/PRD.md#oq-3"* ]]
}

@test "a question scoped to one of a change's documents holds that change's checks" {
  local prd="shaping/shared-calendars--decline-with-note/PRD.md"
  printf '%s\n' '| <a name="oq-3"></a>OQ-3 | Should the note limit live in this PRD or the TRD? | implementation | this document | maintainer decision | — | — |' \
    >> "$B/$prd"
  run "$OQ" blocking "$B" shared-calendars/decline-with-note --level implementation
  [ "$status" -eq 1 ]
  [[ "$output" == *"$prd#oq-3"* ]]
  run "$OQ" blocking "$B" shared-calendars/decline-with-note --level design
  [ "$status" -eq 0 ]

  # Promotion moves the PRD; the question still holds the change.
  mkdir -p "$B/features/shared-calendars/changes"
  mv "$B/shaping/shared-calendars--decline-with-note" "$B/features/shared-calendars/changes/decline-with-note"
  run "$OQ" blocking "$B" shared-calendars/decline-with-note --level release
  [ "$status" -eq 1 ]
  [[ "$output" == *"features/shared-calendars/changes/decline-with-note/PRD.md#oq-3"* ]]
}

@test "archived changes are left out of the index" {
  run "$OQ" index "$B"
  [ "$status" -eq 0 ]
  refute_grep -q "changes/archive" "$B/open-questions.md"
}

@test "foundation snapshots are history: their tables are neither indexed nor validated" {
  mkdir -p "$B/visions" "$B/constitutions"
  cat > "$B/visions/vision-v1.0.0.md" <<'EOF'
# Product Vision

## Open Questions

| ID | Question | Blocking level | Blocks | Resolution | Deferred to | Approval |
|----|----------|----------------|--------|------------|-------------|----------|
| <a name="oq-1"></a>OQ-1 | Should calendars be shareable outside the group? | design | shared-calendars/invite-expiry | maintainer decision | — | — |
EOF
  # An old table in an earlier format must not break every command.
  cat > "$B/constitutions/constitution-v1.0.0.md" <<'EOF'
# Product Constitution

## Open Questions

| ID | Question | Blocking Level | Blocks |
|----|----------|----------------|--------|
| <a name="oq-1"></a>OQ-1 | Do we allow third-party integrations? | someday | everything |
EOF
  run "$OQ" index "$B"
  [ "$status" -eq 0 ] || { echo "status $status: $output" >&2; return 1; }
  refute_grep -qF "visions/" "$B/open-questions.md"
  refute_grep -qF "constitutions/" "$B/open-questions.md"
  run "$OQ" blocking "$B" shared-calendars/invite-expiry --level design
  [[ "$output" != *"visions/"* ]] || { echo "output: $output" >&2; return 1; }
  run "$OQ" check "$B"
  [ "$status" -eq 0 ] || { echo "status $status: $output" >&2; return 1; }
}

@test "stale links in a foundation snapshot affect neither check nor blocking" {
  run "$OQ" index "$B"
  [ "$status" -eq 0 ] || { echo "status $status: $output" >&2; return 1; }
  run "$OQ" blocking "$B" shared-calendars/invite-expiry --level design
  before_status="$status"
  before_output="$output"
  mkdir -p "$B/visions" "$B/constitutions"
  # Snapshots are history: the question they link to was removed, and the
  # heading they link to was renamed, after they were approved.
  cat > "$B/visions/vision-v1.0.0.md" <<'SNAP'
# Product Vision

- Still open: [OQ-9](../open-questions.md#oq-9)
- Self link: [OQ-4](#oq-4)
- [Broader rollout](../roadmap.md#a-heading-renamed-since)
- [Unrebased](research/2026-01-10-market-context.md)
SNAP
  cat > "$B/constitutions/constitution-v1.0.0.md" <<'SNAP'
# Product Constitution

See the [removed question][q].

[q]: ../open-questions.md#oq-99
SNAP
  run "$OQ" check "$B"
  [ "$status" -eq 0 ] || { echo "status $status: $output" >&2; return 1; }
  run "$OQ" blocking "$B" shared-calendars/invite-expiry --level design
  [ "$status" -eq "$before_status" ] || { echo "status $status: $output" >&2; return 1; }
  [ "$output" = "$before_output" ] || { echo "output: $output" >&2; return 1; }
  run "$OQ" index "$B"
  [ "$status" -eq 0 ] || { echo "status $status: $output" >&2; return 1; }
}

@test "the reference treats foundation snapshots as history" {
  homes="$(joined "$REF")"
  grep -qF 'docs/product/visions/' <<< "$homes"
  grep -qF 'docs/product/constitutions/' <<< "$homes"
  grep -qF 'snapshot' <<< "$homes"
}

@test "check reports a stale index and writes nothing" {
  cp "$B/open-questions.md" "$WORK/before.md"
  run "$OQ" check "$B"
  [ "$status" -eq 1 ]
  [[ "$output" == *"stale"* ]]
  cmp "$WORK/before.md" "$B/open-questions.md"
}

@test "an empty bundle gets an index that says so" {
  sed -i.bak '/name="oq-/d' "$B/open-questions.md" "$B/$INVITE" "$B/$EXTEND" && rm "$B"/open-questions.md.bak "$B/$INVITE.bak" "$B/$EXTEND.bak"
  run "$OQ" index "$B"
  [ "$status" -eq 0 ]
  index_block | grep -q "No open or deferred questions."
}

@test "a register without index markers gains an index section once" {
  sed -i.bak '/open-questions index:/d' "$B/open-questions.md" && rm "$B/open-questions.md.bak"
  run "$OQ" index "$B"
  [ "$status" -eq 0 ]
  run "$OQ" index "$B"
  [ "$status" -eq 0 ]
  [ "$(grep -c "open-questions index: begin" "$B/open-questions.md")" -eq 1 ]
  index_row "$INVITE#oq-1"
}

@test "a missing register is refused with a pointer to init.sh" {
  rm "$B/open-questions.md"
  run "$OQ" index "$B"
  [ "$status" -eq 1 ]
  [[ "$output" == *"init.sh"* ]]
  [ ! -e "$B/open-questions.md" ]
}

# --- Row validation ---

# Appends a row to the decline-with-note PRD, runs the index, and expects it
# refused with a message matching $2 and the register unchanged.
expect_refused() {
  printf '%s\n' "$1" >> "$B/shaping/shared-calendars--decline-with-note/PRD.md"
  cp "$B/open-questions.md" "$WORK/before.md"
  run "$OQ" index "$B"
  [ "$status" -eq 1 ] || { echo "status $status: $output" >&2; return 1; }
  [[ "$output" == *"$2"* ]] || { echo "output: $output" >&2; return 1; }
  cmp "$WORK/before.md" "$B/open-questions.md"
}

@test "a deferral without an approval record is refused" {
  expect_refused '| <a name="oq-1"></a>OQ-1 | Can a note be edited? | design | this change | maintainer decision | shared-calendars/edit-notes | — |' \
    "approval"
}

@test "an approval without a date and where it was given is refused" {
  expect_refused '| <a name="oq-1"></a>OQ-1 | Can a note be edited? | design | this change | maintainer decision | shared-calendars/edit-notes | approved |' \
    "approval"
}

@test "a deferral target that is not a question link is refused, and clears no check" {
  expect_refused '| <a name="oq-1"></a>OQ-1 | Can a note be edited? | design | this change | maintainer decision | later | 2026-11-18, https://example.com/review/1 |' \
    "link to the target question's row"

  # The same gap on the fixture's approved deferral holds the design check.
  sed -i.bak 's#\[extend-invitations OQ-1\]([^)]*)#later#' "$B/$INVITE" && rm "$B/$INVITE.bak"
  run "$OQ" blocking "$B" shared-calendars/invite-expiry --level design
  [ "$status" -eq 1 ]
  [[ "$output" == *"$INVITE"*"link to the target question's row"* ]]
}

@test "an approval with an impossible date is refused" {
  sed -i.bak 's#2026-11-18, \[#2026-99-99, [#' "$B/$INVITE" && rm "$B/$INVITE.bak"
  cp "$B/open-questions.md" "$WORK/before.md"
  run "$OQ" index "$B"
  [ "$status" -eq 1 ]
  [[ "$output" == *"2026-99-99 is not a real date"* ]]
  cmp "$WORK/before.md" "$B/open-questions.md"
}

@test "an approval that doesn't link to where it was given is refused" {
  sed -i.bak 's#2026-11-18, \[[^|]*|#2026-11-18, approved in a meeting |#' "$B/$INVITE" && rm "$B/$INVITE.bak"
  run "$OQ" index "$B"
  [ "$status" -eq 1 ]
  [[ "$output" == *"where it was given"* ]]
}

@test "a deferral whose target row does not link back is refused" {
  expect_refused '| <a name="oq-1"></a>OQ-1 | Can a note be edited? | design | this change | maintainer decision | [extend-invitations OQ-1](../shared-calendars--extend-invitations/shaping.md#oq-1) | 2026-11-18, https://example.com/review/1 |' \
    "does not link back"
}

@test "a deferral to a row in the change archive is refused" {
  expect_refused '| <a name="oq-1"></a>OQ-1 | Should invitations carry a reply deadline? | design | this change | maintainer decision | [event-invitations OQ-4](../../features/shared-calendars/changes/archive/2026-10-01-event-invitations/PRD.md#oq-4) | 2026-11-18, https://example.com/review/1 |' \
    "not an open question"
}

@test "a deferral whose target row was removed is refused" {
  sed -i.bak '/name="oq-1"/d' "$B/$EXTEND" && rm "$B/$EXTEND.bak"
  run "$OQ" blocking "$B" shared-calendars/invite-expiry --level design
  [ "$status" -eq 1 ]
  [[ "$output" == *"$EXTEND#oq-1"* ]]
}

@test "a question deferred to its own row is refused, and clears no check" {
  # Without OQ-1 the design check would pass if the self-deferral counted.
  sed -i.bak '/name="oq-1"/d' "$B/$INVITE"
  sed -i.bak 's@\[extend-invitations OQ-1\]([^)]*)@[invite-expiry OQ-2](#oq-2)@; s@expired? | design |@expired? Deferred from [invite-expiry OQ-2](#oq-2). | design |@' "$B/$INVITE"
  rm "$B/$INVITE.bak"
  run "$OQ" blocking "$B" shared-calendars/invite-expiry --level design
  [ "$status" -eq 1 ]
  [[ "$output" == *"$INVITE"*"OQ-2"*"cycle"*"$INVITE#oq-2 -> $INVITE#oq-2"* ]]
}

@test "two questions deferred to each other are refused, and clear no check" {
  # extend-invitations OQ-1 is deferred back to invite-expiry OQ-2, and
  # each row links back to the other.
  sed -i.bak 's@| design | this change | maintainer decision | — | — |$@| design | this change | maintainer decision | [invite-expiry OQ-2](../shared-calendars--invite-expiry/PRD.md#oq-2) | 2026-11-19, #12 |@' "$B/$EXTEND"
  sed -i.bak 's@expired? | design |@expired? Deferred from [extend-invitations OQ-1](../shared-calendars--extend-invitations/shaping.md#oq-1). | design |@' "$B/$INVITE"
  rm "$B/$EXTEND.bak" "$B/$INVITE.bak"
  run "$OQ" blocking "$B" shared-calendars/extend-invitations --level design
  [ "$status" -eq 1 ]
  [[ "$output" == *"$EXTEND"*"OQ-1"*"cycle"* ]]
  [[ "$output" == *"$INVITE"*"OQ-2"*"cycle"* ]]
}

@test "a deferral chain that ends in an open question counts" {
  # extend-invitations OQ-1 is deferred onward to a row in decline-with-note.
  local decline="shaping/shared-calendars--decline-with-note/PRD.md"
  printf '%s\n' '| <a name="oq-1"></a>OQ-1 | Can an organizer extend an invitation that has expired? Deferred from [extend-invitations OQ-1](../shared-calendars--extend-invitations/shaping.md#oq-1). | design | this change | maintainer decision | — | — |' \
    >> "$B/$decline"
  sed -i.bak 's@| design | this change | maintainer decision | — | — |$@| design | this change | maintainer decision | [decline-with-note OQ-1](../shared-calendars--decline-with-note/PRD.md#oq-1) | 2026-11-19, #12 |@' "$B/$EXTEND"
  rm "$B/$EXTEND.bak"
  run "$OQ" blocking "$B" shared-calendars/extend-invitations --level design
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  run "$OQ" blocking "$B" shared-calendars/decline-with-note --level design
  [ "$status" -eq 1 ]
  [[ "$output" == *"$decline#oq-1"* ]]
}

@test "answering a three-row deferral chain removes every row in it" {
  # invite-expiry OQ-2 -> extend-invitations OQ-1 -> decline-with-note OQ-1.
  local decline="shaping/shared-calendars--decline-with-note/PRD.md"
  printf '%s\n' '| <a name="oq-1"></a>OQ-1 | Can an organizer extend an invitation that has expired? Deferred from [extend-invitations OQ-1](../shared-calendars--extend-invitations/shaping.md#oq-1). | design | this change | maintainer decision | — | — |' \
    >> "$B/$decline"
  sed -i.bak 's@| design | this change | maintainer decision | — | — |$@| design | this change | maintainer decision | [decline-with-note OQ-1](../shared-calendars--decline-with-note/PRD.md#oq-1) | 2026-11-19, #12 |@' "$B/$EXTEND"
  rm "$B/$EXTEND.bak"
  run "$OQ" index "$B"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }

  # Answered at the end of the chain. Removing only the first and last rows
  # leaves the middle row deferred to a removed row.
  sed -i.bak '/name="oq-1"/d' "$B/$decline" && rm "$B/$decline.bak"
  sed -i.bak '/name="oq-2"/d' "$B/$INVITE" && rm "$B/$INVITE.bak"
  run "$OQ" index "$B"
  [ "$status" -eq 1 ]
  [[ "$output" == *"$EXTEND"*"OQ-1"* ]]

  # The same PR removes the middle row too.
  sed -i.bak '/name="oq-1"/d' "$B/$EXTEND" && rm "$B/$EXTEND.bak"
  run "$OQ" index "$B"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  refute_grep -qF "$EXTEND" "$B/open-questions.md"
  refute_grep -qF "$decline" "$B/open-questions.md"
  run "$OQ" check "$B"
  [ "$status" -eq 0 ]
}

@test "an unknown blocking level is refused" {
  expect_refused '| <a name="oq-1"></a>OQ-1 | Can a note be edited? | urgent | this change | maintainer decision | — | — |' \
    "blocking level"
}

@test "an unknown resolution method is refused" {
  expect_refused '| <a name="oq-1"></a>OQ-1 | Can a note be edited? | design | this change | guess | — | — |' \
    "resolution"
}

@test "a row without an anchor is refused" {
  expect_refused '| OQ-1 | Can a note be edited? | design | this change | maintainer decision | — | — |' \
    "anchor"
}

@test "a row whose anchor does not match its ID is refused" {
  expect_refused '| <a name="oq-2"></a>OQ-3 | Can a note be edited? | design | this change | maintainer decision | — | — |' \
    'ID cell must start with its anchor, like <a name="oq-3"></a>OQ-3; found "<a name="oq-2"></a>OQ-3"'
}

@test "a duplicate ID within one document is refused" {
  printf '%s\n' '| <a name="oq-1"></a>OQ-1 | Can a note be edited? | design | this change | maintainer decision | — | — |' \
    >> "$B/shaping/shared-calendars--decline-with-note/PRD.md"
  expect_refused '| <a name="oq-1"></a>OQ-1 | Can a note be deleted? | design | this change | maintainer decision | — | — |' \
    "duplicate"
}

@test "a question answered by measurement after shipping cannot block its own change's ship decision" {
  expect_refused '| <a name="oq-1"></a>OQ-1 | Do invitees write notes? | release | this change | measurement after shipping | — | — |' \
    "measurement after shipping"
  sed -i.bak '$d' "$B/shaping/shared-calendars--decline-with-note/PRD.md" && rm "$B/shaping/shared-calendars--decline-with-note/PRD.md.bak"
  expect_refused '| <a name="oq-1"></a>OQ-1 | Do invitees write notes? | design | this change | measurement after shipping | — | — |' \
    "measurement after shipping"
}

@test "a product-wide release question answered by measurement must target a delivery-plan step" {
  local row='| <a name="oq-3"></a>OQ-3 | Do invitees answer sooner once invitations expire? | release | shared-calendars/invite-expiry | measurement after shipping | — | — |'
  awk -v row="$row" '{ print } /name="oq-2"/ { print row }' "$B/open-questions.md" > "$WORK/register.md"
  mv "$WORK/register.md" "$B/open-questions.md"
  run "$OQ" blocking "$B" shared-calendars/invite-expiry --level release
  [ "$status" -eq 1 ]
  [[ "$output" == *"open-questions.md:"*"OQ-3"*"later delivery-plan step"* ]]
}

@test "this change outside a change directory is refused" {
  local row='| <a name="oq-3"></a>OQ-3 | Which regions need their own sender? | release | this change | research | — | — |'
  awk -v row="$row" '{ print } /name="oq-2"/ { print row }' "$B/open-questions.md" > "$WORK/register.md"
  mv "$WORK/register.md" "$B/open-questions.md"
  run "$OQ" index "$B"
  [ "$status" -eq 1 ]
  [[ "$output" == *"this change"* ]]
}

@test "a table with the wrong columns is refused" {
  printf '\n%s\n%s\n' '| ID | Question | Blocking level | Blocks |' '|----|----------|----------------|--------|' \
    >> "$B/shaping/shared-calendars--decline-with-note/PRD.md"
  run "$OQ" index "$B"
  [ "$status" -eq 1 ]
  [[ "$output" == *"columns"* ]]
}

@test "a header typo fails loudly instead of dropping the table" {
  # A table with question rows: its questions must not vanish from the check.
  sed -i.bak 's/| Blocking level |/| Blocking Level |/' "$B/$INVITE" && rm "$B/$INVITE.bak"
  run "$OQ" blocking "$B" shared-calendars/invite-expiry --level design
  [ "$status" -eq 1 ]
  [[ "$output" == *"$INVITE:"*"columns"*"Blocking Level"* ]]
}

@test "a header typo in an empty table is caught by its ID and Question columns" {
  sed -i.bak 's/| Resolution |/| Resolution method |/' "$B/shaping/shared-calendars--decline-with-note/PRD.md"
  run "$OQ" index "$B"
  [ "$status" -eq 1 ]
  [[ "$output" == *"decline-with-note/PRD.md:"*"columns"* ]]
}

@test "any table under an Open Questions heading must use the question columns" {
  printf '\n## Open Questions\n\n%s\n%s\n' '| Question | Owner |' '|----------|-------|' \
    >> "$B/$EXTEND"
  run "$OQ" index "$B"
  [ "$status" -eq 1 ]
  [[ "$output" == *"$EXTEND:"*"columns"* ]]
}

@test "other tables in a document are left alone" {
  printf '\n## Constitution Alignment\n\n%s\n%s\n%s\n' '| Principle or Standard | Status | Notes |' '|---|---|---|' '| Privacy | PASS | — |' \
    >> "$B/$INVITE"
  run "$OQ" index "$B"
  [ "$status" -eq 0 ]
}

@test "--help says valid rows in a pending folder still count and only 0.1.0 tables are skipped" {
  local command text
  for command in index check blocking; do
    run python3 "$OQ" "$command" --help
    [ "$status" -eq 0 ]
    text=$(tr -s '\n ' '  ' <<< "$output")
    grep -qF "valid rows there still count" <<< "$text" || { echo "$command: $output" >&2; return 1; }
    grep -qF "rows of tables still in the 0.1.0 format are skipped" <<< "$text"
    refute_grep -qF "skip features/FEATURE/" <<< "$text"
  done
}

@test "heading anchors match GitHub's for common heading shapes" {
  run python3 -B - "$OQ" <<'PY'
import importlib.util, sys
spec = importlib.util.spec_from_file_location("oq", sys.argv[1])
oq = importlib.util.module_from_spec(spec)
spec.loader.exec_module(oq)
cases = {
    "Plain heading": "plain-heading",
    "_em_ and __strong__": "em-and-strong",
    "*em* and **strong**": "em-and-strong",
    "[Docs](https://example.com)": "docs",
    "snake_case": "snake_case",
    "<kbd>Enter</kbd>": "enter",
    "Call `__init__` with `Promise<Result>`": "call-__init__-with-promiseresult",
    "``Promise<Result>``": "promiseresult",
    "What if `count` < `min` or `count` > `max`?": "what-if-count--min-or-count--max",
    "Keep a < b and c > d": "keep-a--b-and-c--d",
    "A <span class=\"x\">tagged</span> word": "a-tagged-word",
    "Run <span title=\"`x`\">now</span>": "run-now",
    "Call _`run`_": "call-run",
    "Call [`run`](guide.md)": "call-run",
    "Step <!-- note --> one": "step--one",
    "Escaped \\`tick\\` stays": "escaped-tick-stays",
    "Run ``a `b` c`` now": "run-a-b-c-now",
    "Odd `a`` runs": "odd-a-runs",
    "Use [`npm install`](https://example.com)": "use-npm-install",
    "Use _the `cache` key_": "use-the-cache-key",
    "Use __the `cache` key__": "use-the-cache-key",
}
bad = [(h, oq.slug(h), want) for h, want in cases.items() if oq.slug(h) != want]
print(bad)
sys.exit(1 if bad else 0)
PY
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
}
