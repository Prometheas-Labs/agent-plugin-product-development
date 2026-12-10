#!/usr/bin/env bats

# Tests for scripts/feature-tags.py: `@feature` tags in documentation
# comments, the `features/<feature-id>/` path convention, the source roots
# and exclusions it scans, and the references that document it.

SKILL_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
SCRIPT="$SKILL_DIR/scripts/feature-tags.py"
REF="$SKILL_DIR/references/feature-tags.md"
HANDOFF="$SKILL_DIR/references/implementation-handoff.md"

setup() {
  PROJECT="$BATS_TEST_TMPDIR/project"
  mkdir -p "$PROJECT/docs/product/features/workspace-invitations" \
           "$PROJECT/docs/product/features/shared-calendars" \
           "$PROJECT/src"
  cd "$PROJECT"
}

# Writes stdin to a file under the project, creating its directories.
put() {
  mkdir -p "$(dirname "$1")"
  cat > "$1"
}

check() {
  run python3 "$SCRIPT" check "$@"
}

# Prints a file with wrapped lines joined, so a sentence matches wherever
# it breaks.
joined() {
  tr -s '\n ' '  ' < "$1"
}

# Fails unless grep runs and finds no match. A bare `! grep` mid-test never
# fails a bats test, and a missing file must not pass as "no match".
refute_grep() {
  local rc=0
  grep "$@" >/dev/null || rc=$?
  [ "$rc" -eq 1 ] || { echo "refute_grep $* exited $rc" >&2; return 1; }
}

# --- Comment forms -----------------------------------------------------------

@test "SKILL.md routes to the feature-tags reference and script" {
  local row
  row=$(grep '^| Feature tags |' "$SKILL_DIR/SKILL.md")
  grep -qF '| [feature-tags.md](references/feature-tags.md) |' <<< "$row"
  grep -qF '"<skill-dir>/scripts/feature-tags.py" check' <<< "$row"
}

@test "a /** */ block comment tag naming an existing feature passes" {
  put src/reminders.ts <<'EOF'
/**
 * Sends invitation reminders.
 * @feature workspace-invitations
 */
export function sendReminders() {}
EOF
  check src
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"1 tag"* ]]
}

@test "a /** */ block comment tag naming an unknown feature fails" {
  put src/Reminders.java <<'EOF'
public class Reminders {
  /** Sends reminders. @feature workspace-invites */
  void send() {}
}
EOF
  check src
  echo "$output"
  [ "$status" -eq 1 ]
  [[ "$output" == *"src/Reminders.java:2: @feature workspace-invites"* ]]
  [[ "$output" == *"docs/product/features/workspace-invites/"* ]]
}

@test "a Python module or function docstring tag is recognized" {
  put src/reminders.py <<'EOF'
"""Invitation reminders.

@feature workspace-invitations
"""


def send():
    """Send one reminder.

    @feature shared-calendars
    """
EOF
  check src
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"2 tags"* ]]

  put src/digest.py <<'EOF'
class Digest:
    """Weekly digest.

    @feature weekly-digest
    """
EOF
  check src
  echo "$output"
  [ "$status" -eq 1 ]
  [[ "$output" == *"src/digest.py:4: @feature weekly-digest"* ]]
}

@test "a Rust /// doc comment tag is recognized" {
  put src/lib.rs <<'EOF'
/// Sends invitation reminders.
/// @feature workspace-invitations
pub fn send_reminders() {}
EOF
  check src
  [ "$status" -eq 0 ]

  put src/digest.rs <<'EOF'
/// @feature weekly-digest
pub fn digest() {}
EOF
  check src
  [ "$status" -eq 1 ]
  [[ "$output" == *"src/digest.rs:1: @feature weekly-digest"* ]]
}

@test "a Rust lifetime or char literal does not hide a doc comment" {
  put src/longest.rs <<'EOF'
fn longest<'a>(x: &'a str) -> &'a str { x } /** @feature weekly-digest */
EOF
  put src/quote.rs <<'EOF'
const Q: char = '"'; /// @feature weekly-digest
EOF
  check src
  echo "$output"
  [ "$status" -eq 1 ]
  [[ "$output" == *"src/longest.rs:1: @feature weekly-digest"* ]]
  [[ "$output" == *"src/quote.rs:1: @feature weekly-digest"* ]]
}

@test "a Rust block comment nests, so its inner close does not end it" {
  put src/nested.rs <<'EOF'
/* outer /* inner */ still outer
/// @feature weekly-digest
*/
/** Shares calendars. /* note */ @feature shared-calendars */
pub fn share() {}
EOF
  check src
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"1 tag"* ]]

  # Languages without nesting end a comment at its first close.
  put src/nested.c <<'EOF'
/* outer /* inner */ /** @feature weekly-digest */
EOF
  check src
  [ "$status" -eq 1 ]
  [[ "$output" == *"src/nested.c:1: @feature weekly-digest"* ]]
}

@test "a //! inner doc comment tag is recognized" {
  put src/calendar.rs <<'EOF'
//! Calendar sharing.
//! @feature shared-calendars
EOF
  check src
  [ "$status" -eq 0 ]

  put src/digest.rs <<'EOF'
//! @feature weekly-digest
EOF
  check src
  [ "$status" -eq 1 ]
  [[ "$output" == *"src/digest.rs:1: @feature weekly-digest"* ]]
}

@test "a Swift /// doc comment tag is recognized" {
  put src/Reminders.swift <<'EOF'
/// Sends invitation reminders.
/// - @feature workspace-invitations
func sendReminders() {}
EOF
  check src
  [ "$status" -eq 0 ]

  put src/Digest.swift <<'EOF'
/// @feature weekly-digest
func digest() {}
EOF
  check src
  [ "$status" -eq 1 ]
}

@test "a # comment tag in a shell script is recognized, by extension or shebang" {
  put src/send-reminders.sh <<'EOF'
#!/usr/bin/env bash
# Sends invitation reminders.
# @feature workspace-invitations
echo sending
EOF
  check src
  [ "$status" -eq 0 ]

  put src/bin/digest <<'EOF'
#!/bin/sh
# @feature weekly-digest
EOF
  check src
  [ "$status" -eq 1 ]
  [[ "$output" == *"src/bin/digest:2: @feature weekly-digest"* ]]
}

@test "a shell shebang is recognized after an unrecognized extension" {
  put src/deploy.local <<'EOF'
#!/bin/sh
# @feature weekly-digest
EOF
  put src/notify.v2 <<'EOF'
#!/usr/bin/env bash
# @feature shared-calendars
EOF
  # Markdown stays unscanned whatever its first line.
  put src/notes.md <<'EOF'
#!/bin/sh
# @feature weekly-digest
EOF
  check src
  echo "$output"
  [ "$status" -eq 1 ]
  [[ "$output" == *"src/deploy.local:2: @feature weekly-digest"* ]]
  [[ "$output" == *"2 tags"* ]]
  refute_grep -F "notes.md" <<< "$output"
}

@test "a # comment tag in YAML is recognized" {
  put src/jobs/reminders.yaml <<'EOF'
# Reminder schedule.
# @feature workspace-invitations
schedule: "0 9 * * *"
EOF
  check src
  [ "$status" -eq 0 ]

  put src/jobs/digest.yml <<'EOF'
  # @feature weekly-digest
schedule: weekly
EOF
  check src
  [ "$status" -eq 1 ]
  [[ "$output" == *"src/jobs/digest.yml:1: @feature weekly-digest"* ]]
}

@test "a # comment after shell code, outside quotes, is recognized" {
  put src/send.sh <<'EOF'
echo sending # @feature weekly-digest
echo "not # @feature weekly-digest" 'nor # @feature weekly-digest'
echo don\'t # @feature shared-calendars
echo a#@feature weekly-digest ${#feature} $# @feature
EOF
  check src
  echo "$output"
  [ "$status" -eq 1 ]
  [[ "$output" == *"src/send.sh:1: @feature weekly-digest"* ]]
  [[ "$output" == *"1 feature-tag problem (2 tags"* ]]
}

@test "a # comment after YAML content, outside quotes, is recognized" {
  put src/jobs/digest.yaml <<'EOF'
schedule: weekly # @feature weekly-digest
title: "not # @feature weekly-digest"
label: 'nor # @feature weekly-digest'
url: https://example.test/#@feature
note: don't panic # @feature shared-calendars
EOF
  check src
  echo "$output"
  [ "$status" -eq 1 ]
  [[ "$output" == *"src/jobs/digest.yaml:1: @feature weekly-digest"* ]]
  [[ "$output" == *"1 feature-tag problem (2 tags"* ]]
}

@test "a file can carry more than one tag" {
  put src/sync.ts <<'EOF'
/**
 * Syncs invitations into calendars.
 * @feature workspace-invitations
 * @feature shared-calendars
 */
export function sync() {}
EOF
  check src
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"2 tags"* ]]
}

@test "a tag without a valid feature ID is reported" {
  put src/broken.ts <<'EOF'
/** @feature Workspace_Invitations */
export const a = 1;
/** @feature */
export const b = 2;
EOF
  check src
  echo "$output"
  [ "$status" -eq 1 ]
  [[ "$output" == *"src/broken.ts:1:"*"Workspace_Invitations"* ]]
  [[ "$output" == *"src/broken.ts:3:"* ]]
}

# --- What is not a tag ---------------------------------------------------------

@test "@feature inside a string literal is not a tag" {
  put src/strings.ts <<'EOF'
const a = "@feature weekly-digest";
const b = '/** @feature weekly-digest */';
const c = `
/** @feature weekly-digest */
`;
export { a, b, c };
EOF
  put src/after-template.ts <<'EOF'
const help = `
/**
 * @feature weekly-digest
 */
`;
/** @feature shared-calendars */
export { help };
EOF
  put src/strings.py <<'EOF'
"""Strings."""

MESSAGE = "@feature weekly-digest"
TEMPLATE = """
@feature weekly-digest
"""
EOF
  put src/strings.rs <<'EOF'
const A: &str = "/// @feature weekly-digest";
EOF
  check src
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"1 tag"* ]]
}

@test "a Go raw string ends at its backtick even after a backslash" {
  put src/paths.go <<'EOF'
package paths

var root = `C:\`

/** @feature weekly-digest */
func Root() string { return root }
EOF
  check src
  echo "$output"
  [ "$status" -eq 1 ]
  [[ "$output" == *"src/paths.go:5: @feature weekly-digest"* ]]

  # A JavaScript template string keeps its escapes.
  rm src/paths.go
  put src/template.js <<'EOF'
const s = `a \` /** @feature weekly-digest */ b`;
EOF
  check src
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"0 tags"* ]]
}

@test "@feature inside a Rust string spanning lines is not a tag" {
  put src/help.rs <<'EOF'
const HELP: &str = r#"
/** @feature weekly-digest */
"#;
const RAW: &[u8] = br##"
/// @feature weekly-digest "# still inside
"##;
const PLAIN: &str = "
//! @feature weekly-digest
";
/// @feature shared-calendars
pub fn help() {}
EOF
  check src
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"1 tag"* ]]
}

@test "@feature inside a shell or YAML quoted string spanning lines is not a tag" {
  put src/notify.sh <<'EOF'
echo "first line
# @feature weekly-digest
"
MESSAGE='
# @feature weekly-digest
'
ANSI=$'it\'s
# @feature weekly-digest
'
# @feature shared-calendars
EOF
  put src/notify.yaml <<'EOF'
title: "first
  # @feature weekly-digest
  end"
note: 'it''s
  # @feature weekly-digest
  done'
# @feature shared-calendars
EOF
  check src
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"2 tags"* ]]
}

@test "@feature in a YAML block scalar or a shell heredoc is not a tag" {
  put src/ci.yaml <<'EOF'
steps:
  - run: |
      # @feature weekly-digest
      echo done
EOF
  put src/notes.sh <<'EOF'
cat <<'NOTE'
# @feature weekly-digest
NOTE
EOF
  check src
  echo "$output"
  [ "$status" -eq 0 ]
}

@test "a YAML block scalar under a bare - entry hides its content, and ends at the entry's indentation" {
  put src/steps.yaml <<'EOF'
- |
  # @feature weekly-digest
  echo done
- >-
  # @feature weekly-digest
steps:
  - |
    # @feature weekly-digest
  # @feature shared-calendars
EOF
  check src
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"1 tag"* ]]
}

@test "a shell heredoc with a quoted or dashed delimiter hides its body up to the full delimiter" {
  put src/heredocs.sh <<'SCRIPT'
cat <<'END-OF-TEXT'
# @feature weekly-digest
END
# @feature weekly-digest
END-OF-TEXT
cat <<"EOF"
# @feature weekly-digest
EOF
cat << \DONE
# @feature weekly-digest
DONE
cat <<A <<'B-2'
# @feature weekly-digest
A
# @feature weekly-digest
B-2
echo $((1 << 2))
# @feature shared-calendars
SCRIPT
  printf 'cat <<-EOF\n\t# @feature weekly-digest\n\tEOF\n# @feature workspace-invitations\n' > src/dashed.sh
  check src
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"2 tags"* ]]
}

@test "a shell heredoc delimiter may start with a digit" {
  put src/numbered.sh <<'SCRIPT'
cat <<1EOF
# @feature weekly-digest
1EOF
cat <<'2END'
# @feature weekly-digest
2END
# @feature workspace-invitations
SCRIPT
  check src
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"1 tag"* ]]
}

@test "a shell here-string is not a heredoc" {
  put src/greet.sh <<'EOF'
read -r name <<< "guest"
read -r role <<<"$ROLE"
# @feature weekly-digest
EOF
  check src
  echo "$output"
  [ "$status" -eq 1 ]
  [[ "$output" == *"src/greet.sh:3: @feature weekly-digest"* ]]
}

@test "@feature inside a quoted value in a YAML flow collection is not a tag" {
  put src/flow.yaml <<'EOF'
env: {"MESSAGE":"example # @feature weekly-digest"}
list: ["a","b # @feature weekly-digest"]
multi: {KEY:"first
  # @feature weekly-digest
  end", OTHER: 'x'}
url: http://example.com/{id} # @feature shared-calendars
EOF
  check src
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"1 tag"* ]]
}

@test "a YAML block scalar after an anchor or tag hides its content" {
  put src/anchored.yaml <<'EOF'
script: &bootstrap |
  # @feature weekly-digest
other: !!str >-
  # @feature weekly-digest
steps:
  - &step |
    # @feature weekly-digest
# @feature shared-calendars
EOF
  check src
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"1 tag"* ]]
}

@test "@feature in a Markdown file is not a tag" {
  put src/README.md <<'EOF'
Tag code with `@feature weekly-digest`.

```ts
/** @feature weekly-digest */
```
EOF
  check src
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"0 tags"* ]]
}

@test "@feature in an ordinary comment or in prose is not a tag" {
  put src/plain.ts <<'EOF'
// mentions @feature weekly-digest in passing
/* @feature weekly-digest */
export const x = 1; // @feature weekly-digest
EOF
  put src/notes.txt <<'EOF'
@feature weekly-digest
EOF
  check src
  echo "$output"
  [ "$status" -eq 0 ]
}

# --- Path convention -------------------------------------------------------------

@test "a file under features/<feature-id>/ naming an existing feature passes" {
  put src/features/shared-calendars/colors.json <<'EOF'
{"palette": ["teal"]}
EOF
  put src/assets/features/workspace-invitations/icons/invite.svg <<'EOF'
<svg/>
EOF
  check src
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"2 paths"* ]]
}

@test "a file under features/<feature-id>/ naming an unknown feature fails" {
  put src/features/weekly-digest/schedule.json <<'EOF'
{"day": "monday"}
EOF
  check src
  echo "$output"
  [ "$status" -eq 1 ]
  [[ "$output" == *"src/features/weekly-digest/schedule.json: path names features/weekly-digest/"* ]]
}

@test "the features/<feature-id>/ pair is matched inside the source root, not above it" {
  put src/features/generated/assets/logo.svg <<'EOF'
<svg/>
EOF
  check src/features/generated/assets
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"0 paths"* ]]

  check src
  [ "$status" -eq 1 ]
  [[ "$output" == *"path names features/generated/"* ]]
}

@test "a file directly inside a features/ directory is unmapped" {
  put src/features/index.json <<'EOF'
{}
EOF
  check src
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"0 paths"* ]]
}

# --- Roots and exclusions -----------------------------------------------------------

@test "docs/product/ is skipped even inside a scanned root" {
  put docs/product/features/shared-calendars/examples/sync.ts <<'EOF'
/** @feature weekly-digest */
EOF
  put docs/product/features/shared-calendars/features/weekly-digest/x.json <<'EOF'
{}
EOF
  put src/app.ts <<'EOF'
/** @feature shared-calendars */
EOF
  check .
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"1 tag"* ]]
}

@test "dot-directories are skipped" {
  put .cache/features/weekly-digest/x.json <<'EOF'
{}
EOF
  put src/.generated/digest.ts <<'EOF'
/** @feature weekly-digest */
EOF
  check .
  echo "$output"
  [ "$status" -eq 0 ]
}

@test "a source root inside docs/product/ is skipped" {
  put docs/product/features/shared-calendars/examples/sync.ts <<'EOF'
/** @feature weekly-digest */
EOF
  check docs/product/features
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"source root docs/product/features is skipped"* ]]

  check docs/product
  [ "$status" -eq 0 ]
  [[ "$output" == *"0 tags"* ]]
}

@test "a source root inside a dot-directory is skipped" {
  put src/.generated/digest.ts <<'EOF'
/** @feature weekly-digest */
EOF
  put src/.generated/nested/more.ts <<'EOF'
/** @feature weekly-digest */
EOF
  check src/.generated
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"0 tags"* ]]

  check src/.generated/nested
  [ "$status" -eq 0 ]
  [[ "$output" == *"0 tags"* ]]
}

@test "a source root inside an excluded directory is skipped" {
  put src/test/fixtures/subdir/stale.ts <<'EOF'
/** @feature weekly-digest */
EOF
  check src/test/fixtures/subdir
  [ "$status" -eq 1 ]

  check src/test/fixtures/subdir --exclude src/test/fixtures
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"0 tags"* ]]
  [[ "$output" != *"matched no directory"* ]]
}

@test "docs/product/ stays skipped when --product names another bundle" {
  mkdir -p product-docs/features/weekly-digest
  put docs/product/features/shared-calendars/examples/sync.ts <<'EOF'
/** @feature shared-calendars */
EOF
  put product-docs/features/weekly-digest/examples/digest.ts <<'EOF'
/** @feature missing-feature */
EOF
  put src/digest.ts <<'EOF'
/** @feature weekly-digest */
EOF
  check . --product product-docs
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"1 tag"* ]]

  check docs/product --product product-docs
  [ "$status" -eq 0 ]
  [[ "$output" == *"0 tags"* ]]
}

@test "an excluded directory is skipped" {
  put src/test/fixtures/stale.ts <<'EOF'
/** @feature weekly-digest */
EOF
  put src/acceptance/features/step_definitions/steps.ts <<'EOF'
export {};
EOF
  check src
  [ "$status" -eq 1 ]

  check src --exclude src/test/fixtures --exclude src/acceptance/features
  echo "$output"
  [ "$status" -eq 0 ]
}

@test "an exclusion may use wildcards within a path segment" {
  put packages/web/features/step_definitions/steps.ts <<'EOF'
export {};
EOF
  put packages/api/features/step_definitions/steps.ts <<'EOF'
export {};
EOF
  check packages --exclude 'packages/*/features'
  echo "$output"
  [ "$status" -eq 0 ]

  check packages --exclude 'packages/*'
  [ "$status" -eq 0 ]

  check packages --exclude '*/features'
  [ "$status" -eq 1 ]
}

@test "several source roots are scanned, and only those" {
  put lib/a.ts <<'EOF'
/** @feature shared-calendars */
EOF
  put scripts/b.sh <<'EOF'
# @feature weekly-digest
EOF
  check src lib
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"1 tag"* ]]

  check src lib scripts
  [ "$status" -eq 1 ]
}

@test "overlapping source roots report the same problems in either order" {
  put src/features/retired/notes.ts <<'EOF'
/** @feature shared-calendars */
EOF
  check src src/features/retired
  echo "$output"
  [ "$status" -eq 1 ]
  [[ "$output" == *"src/features/retired/notes.ts: path names features/retired/"* ]]
  [[ "$output" == *"1 feature-tag problem (1 tag and 1 path checked)"* ]]

  check src/features/retired src
  echo "$output"
  [ "$status" -eq 1 ]
  [[ "$output" == *"src/features/retired/notes.ts: path names features/retired/"* ]]
  [[ "$output" == *"1 feature-tag problem (1 tag and 1 path checked)"* ]]

  check src src
  [[ "$output" == *"1 feature-tag problem (1 tag and 1 path checked)"* ]]
}

@test "--exclude . skips the working directory and every root under it" {
  put src/stale.ts <<'EOF'
/** @feature weekly-digest */
EOF
  check src --exclude .
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"0 tags"* ]]
  [[ "$output" != *"matched no directory"* ]]

  check . --exclude .
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"0 tags"* ]]
}

@test "--product points the check at another bundle" {
  mkdir -p product-docs/features/weekly-digest
  put src/digest.ts <<'EOF'
/** @feature weekly-digest */
EOF
  check src
  [ "$status" -eq 1 ]

  check src --product product-docs
  echo "$output"
  [ "$status" -eq 0 ]
}

@test "a source file that cannot be read is a problem" {
  [ "$(id -u)" -ne 0 ] || skip "root reads files whatever their mode"
  put src/locked.sh <<'EOF'
# @feature workspace-invitations
EOF
  chmod 000 src/locked.sh
  check src
  chmod 644 src/locked.sh
  echo "$output"
  [ "$status" -eq 1 ]
  [[ "$output" == *"src/locked.sh: cannot read"* ]]
  [[ "$output" == *"1 feature-tag problem"* ]]
}

@test "a source directory that cannot be listed is a problem" {
  [ "$(id -u)" -ne 0 ] || skip "root lists directories whatever their mode"
  put src/private/job.sh <<'EOF'
# @feature workspace-invitations
EOF
  chmod 000 src/private
  check src
  chmod 755 src/private
  echo "$output"
  [ "$status" -eq 1 ]
  [[ "$output" == *"src/private: cannot read directory"* ]]
}

@test "a binary file is skipped without a problem" {
  printf '# @feature weekly-digest\n\0\001\002' > src/blob.sh
  check src
  echo "$output"
  [ "$status" -eq 0 ]
  [[ "$output" == *"0 tags"* ]]
}

@test "a missing source root is a usage error" {
  check missing
  echo "$output"
  [ "$status" -eq 2 ]
  [[ "$output" == *"missing"* ]]
}

@test "no source root is a usage error" {
  check
  [ "$status" -eq 2 ]
}

@test "a renamed feature fails the check until the code is updated" {
  put src/reminders.ts <<'EOF'
/** @feature workspace-invitations */
EOF
  check src
  [ "$status" -eq 0 ]

  mv docs/product/features/workspace-invitations docs/product/features/invitations
  check src
  [ "$status" -eq 1 ]

  sed -i.bak 's/workspace-invitations/invitations/' src/reminders.ts
  rm src/reminders.ts.bak
  check src
  [ "$status" -eq 0 ]
}

# --- Documentation ---------------------------------------------------------------

@test "the reference documents the tag, path convention, roots, exclusions, unmapped cases and check" {
  [ -f "$REF" ]
  for heading in "## Tags in code" "## Path convention" "## Source roots and exclusions" \
                 "## Unmapped files" "## The check" "## Running the check in CI" "## Known limits"; do
    grep -qxF "$heading" "$REF" || { echo "missing heading: $heading" >&2; return 1; }
  done
  grep -qF '@feature <feature-id>' "$REF"
  grep -qF 'features/<feature-id>/' "$REF"
  grep -qE 'scripts/feature-tags\.py"? check' "$REF"
}

@test "the reference follows the skill's reference conventions" {
  head -3 "$REF" | grep -q "^Load this reference when"
  grep -qF "[CONTEXT.md](../CONTEXT.md)" "$REF"
}

@test "the reference carries a GitHub Actions example that runs the check" {
  awk '/^```yaml$/{on=1;next} on&&/^```$/{exit} on' "$REF" > "$BATS_TEST_TMPDIR/workflow.yaml"
  grep -qF 'on:' "$BATS_TEST_TMPDIR/workflow.yaml"
  grep -qF 'actions/checkout@' "$BATS_TEST_TMPDIR/workflow.yaml"
  grep -qE 'feature-tags\.py"? check' "$BATS_TEST_TMPDIR/workflow.yaml"
}

@test "the reference's check examples don't exclude every features directory" {
  refute_grep -F 'apps/*/features' "$REF"
  refute_grep -F 'packages/*/features' "$REF"
  awk '/^```yaml$/{on=1;next} on&&/^```$/{exit} on' "$REF" > "$BATS_TEST_TMPDIR/workflow.yaml"
  grep -qE -- '--exclude [^ ]*fixtures' "$BATS_TEST_TMPDIR/workflow.yaml"
}

@test "the reference pins the skill checkout to a full commit SHA that contains the script" {
  awk '/^```yaml$/{on=1;next} on&&/^```$/{exit} on' "$REF" > "$BATS_TEST_TMPDIR/workflow.yaml"
  grep -qF 'ref: <full-commit-sha>' "$BATS_TEST_TMPDIR/workflow.yaml"
  grep -qF 'full 40-character commit SHA' <<< "$(joined "$REF")"
  grep -qF 'contains `scripts/feature-tags.py`' <<< "$(joined "$REF")"
}

@test "the reference says what the check proves and what reviewers verify" {
  local text
  text="$(joined "$REF")"
  grep -qF 'The check validates only that each referenced feature ID exists' <<< "$text"
  grep -qF 'Reviewers verify the intended mapping against the handoff' <<< "$text"
  refute_grep -F 'checks it with the check above' "$REF"
}

@test "the reference keeps generated code listings out of feature directories" {
  local text
  text="$(joined "$REF")"
  grep -qF 'list documents and bundle assets but never implementation code' <<< "$text"
  refute_grep -F 'list documents only' "$REF"
}

@test "the reference says the check fails only when a referenced ID disappears" {
  local text
  text="$(joined "$REF")"
  grep -qF 'fails only when a referenced feature ID disappears' <<< "$text"
  grep -qF 'A split that keeps the old ID passes' <<< "$text"
  refute_grep -F 'renamed, split, merged or dropped, the check fails' "$REF"
}

@test "SKILL.md links the feature-tags reference" {
  grep -qF 'references/feature-tags.md' "$SKILL_DIR/SKILL.md"
}

@test "the handoff reference carries the tagging instruction" {
  local text
  text="$(joined "$HANDOFF")"
  grep -qF "links to the change's feature" <<< "$text"
  grep -qF 'feature-tags.md' "$HANDOFF"
}

@test "the handoff allows the path convention and leaves the mapping to reviewers" {
  local text section
  text="$(joined "$HANDOFF")"
  grep -qF 'by the path convention' <<< "$text"
  grep -qF 'validates only that referenced feature IDs exist' <<< "$text"
  grep -qF 'reviewers verify the intended mapping against the handoff' <<< "$text"
  # The template's own section says the same.
  section="$(awk '/^## Feature tags$/{on=1;next} on&&/^## /{exit} on' "$HANDOFF" | tr -s '\n ' '  ')"
  grep -qF 'features/{feature}/' <<< "$section"
  grep -qF 'reviewers verify' <<< "$section"
}
