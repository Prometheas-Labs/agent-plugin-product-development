#!/usr/bin/env bats

# Tests for scripts/init.sh — product documentation initialization

SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
INIT_SCRIPT="$SCRIPT_DIR/scripts/init.sh"
# Every file init.sh writes, named as in templates/.
SCAFFOLD=(README.md AGENTS.md open-questions.md ideas/AGENTS.md shaping/AGENTS.md features/AGENTS.md)

setup() {
  TEST_PROJECT="$(mktemp -d)"
}

teardown() {
  rm -rf "$TEST_PROJECT"
}

# Fails unless grep runs and finds no match. A bare `! grep` mid-test never
# fails a bats test, and a missing file must not pass as "no match".
refute_grep() {
  local rc=0
  grep "$@" >/dev/null || rc=$?
  [ "$rc" -eq 1 ] || { echo "refute_grep $* exited $rc" >&2; return 1; }
}

# --- Scaffolding ---

@test "creates every scaffold file and reports it" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "TestApp"
  [ "$status" -eq 0 ]
  local file
  for file in "${SCAFFOLD[@]}"; do
    [ -f "$TEST_PROJECT/docs/product/$file" ] || { echo "missing $file" >&2; return 1; }
    [[ "$output" == *"CREATE  $TEST_PROJECT/docs/product/$file"* ]]
  done
}

@test "each scaffold file holds its whole template, with every placeholder filled" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "TestApp"
  [ "$status" -eq 0 ]
  local file target
  for file in "${SCAFFOLD[@]}"; do
    target="$TEST_PROJECT/docs/product/$file"
    refute_grep -q '{{' "$target"
    # In order, only the template's lines with a placeholder differ.
    refute_grep '^< ' <<< "$(diff "$SCRIPT_DIR/templates/$file.tmpl" "$target" | grep -v '{{')"
  done
}

# --- Placeholder substitution ---

@test "substitutes project name in README" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "TestApp"
  grep -q "TestApp" "$TEST_PROJECT/docs/product/README.md"
}

@test "humanizes surfaces in boundary rule prose" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X" --surfaces "mobile,web,tv"
  grep -q "a phone, a browser, or a TV" "$TEST_PROJECT/docs/product/README.md"
}

@test "humanizes two surfaces without Oxford comma" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X" --surfaces "mobile,web"
  grep -q "a phone or a browser" "$TEST_PROJECT/docs/product/README.md"
}

@test "humanizes single surface without 'or'" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X" --surfaces "mobile"
  grep -q "a phone" "$TEST_PROJECT/docs/product/README.md"
}

@test "passes through unknown surface names" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X" --surfaces "desktop"
  grep -q "desktop" "$TEST_PROJECT/docs/product/README.md"
}

@test "substitutes platform scenario example" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X" \
    --platform-scenario-example "Every event has an organizer."
  grep -qF "Every event has an organizer." "$TEST_PROJECT/docs/product/README.md"
}

@test "substitutes surface scenario example" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X" \
    --surface-scenario-example "Double-tap a day to create an event."
  grep -qF "Double-tap a day to create an event." "$TEST_PROJECT/docs/product/README.md"
}

# --- Skip existing files ---

@test "skips README if it already exists" {
  mkdir -p "$TEST_PROJECT/docs/product"
  echo "existing content" > "$TEST_PROJECT/docs/product/README.md"

  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "NewName"
  [ "$status" -eq 0 ]

  # Original content preserved
  grep -q "existing content" "$TEST_PROJECT/docs/product/README.md"
  # New content not written
  refute_grep -q "NewName" "$TEST_PROJECT/docs/product/README.md"
}

@test "skips AGENTS.md if it already exists" {
  mkdir -p "$TEST_PROJECT/docs/product"
  echo "existing agents" > "$TEST_PROJECT/docs/product/AGENTS.md"

  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "NewName"
  [ "$status" -eq 0 ]

  grep -q "existing agents" "$TEST_PROJECT/docs/product/AGENTS.md"
}

@test "skips features directory if it already exists" {
  mkdir -p "$TEST_PROJECT/docs/product/features/shared-calendars"

  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]

  # Existing subdirectory preserved
  [ -d "$TEST_PROJECT/docs/product/features/shared-calendars" ]
}

@test "created files take their mode from the umask" {
  umask 022
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  [[ "$(ls -l "$TEST_PROJECT/docs/product/README.md")" == "-rw-r--r--"* ]]
}

# Copies the script and its templates so a test can alter a template.
copy_skill() {
  SKILL_COPY="$(mktemp -d)"
  cp -R "$SCRIPT_DIR/scripts" "$SCRIPT_DIR/templates" "$SKILL_COPY/"
}

@test "a failed render leaves no file behind, so a retry creates it" {
  copy_skill
  mv "$SKILL_COPY/templates/AGENTS.md.tmpl" "$SKILL_COPY/AGENTS.md.tmpl.bak"

  run "$SKILL_COPY/scripts/init.sh" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -ne 0 ]
  [ ! -e "$TEST_PROJECT/docs/product/AGENTS.md" ]
  [ -z "$(find "$TEST_PROJECT/docs/product" -name '.*.tmp.*')" ]

  mv "$SKILL_COPY/AGENTS.md.tmpl.bak" "$SKILL_COPY/templates/AGENTS.md.tmpl"
  run "$SKILL_COPY/scripts/init.sh" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  [ -s "$TEST_PROJECT/docs/product/AGENTS.md" ]
  rm -rf "$SKILL_COPY"
}

# Waits up to 5 seconds for a background job and returns its status. On
# timeout it kills the job and the job's children, reaps it, and returns 124.
wait_bounded() {
  local pid="$1" tries=0
  while kill -0 "$pid" 2>/dev/null; do
    tries=$((tries + 1))
    if [ "$tries" -ge 100 ]; then
      pkill -P "$pid" 2>/dev/null || true
      kill "$pid" 2>/dev/null || true
      sleep 0.5
      pkill -KILL -P "$pid" 2>/dev/null || true
      kill -KILL "$pid" 2>/dev/null || true
      wait "$pid" 2>/dev/null || true
      return 124
    fi
    sleep 0.05
  done
  wait "$pid"
}

# Runs init in the background with README.md.tmpl replaced by a FIFO, so the
# script stops mid-render after its existence check. Once the temp file exists,
# runs the command in "$@" to put something at the target, then releases the
# render. Uses SKILL_COPY if the test already made one. Sets RACE_STATUS and
# RACE_OUT. Every wait is bounded, so a regression fails the test instead of
# hanging it.
race_readme() {
  [ -n "${SKILL_COPY:-}" ] || copy_skill
  local template="$SKILL_COPY/templates/README.md.tmpl"
  local real="$SKILL_COPY/README.md.tmpl.real"
  mv "$template" "$real"
  mkfifo "$template"
  RACE_OUT="$SKILL_COPY/out"

  "$SKILL_COPY/scripts/init.sh" "$TEST_PROJECT" --non-interactive --project-name "X" \
    > "$RACE_OUT" 2>&1 3>&- &
  local pid=$!

  local tries=0
  until [ -n "$(find "$TEST_PROJECT/docs/product" -maxdepth 1 -name '.README.md.tmp.*' 2>/dev/null)" ]; do
    tries=$((tries + 1))
    if [ "$tries" -ge 100 ]; then
      wait_bounded "$pid" || true
      echo "no temp file appeared before rendering" >&2
      return 1
    fi
    sleep 0.05
  done

  "$@"

  # The writer blocks until the script opens the FIFO. If the script never
  # does, the writer is killed rather than left blocking.
  ( exec cat "$real" > "$template" ) 3>&- &
  local writer=$!
  RACE_STATUS=0
  wait_bounded "$pid" || RACE_STATUS=$?
  kill "$writer" 2>/dev/null || true
  wait "$writer" 2>/dev/null || true
  [ "$RACE_STATUS" -ne 124 ] || { echo "init did not finish" >&2; return 1; }
}

@test "never replaces a file that appears while it renders" {
  race_readme sh -c 'echo "written by another run" > "$1"' _ "$TEST_PROJECT/docs/product/README.md"

  [ "$RACE_STATUS" -eq 0 ]
  [ "$(cat "$TEST_PROJECT/docs/product/README.md")" = "written by another run" ]
  grep -q "SKIP  $TEST_PROJECT/docs/product/README.md" "$RACE_OUT"
  [ -z "$(find "$TEST_PROJECT/docs/product" -name '.*.tmp.*')" ]
  rm -rf "$SKILL_COPY"
}

@test "never links into a directory that appears at the target while it renders" {
  race_readme mkdir "$TEST_PROJECT/docs/product/README.md"

  [ -d "$TEST_PROJECT/docs/product/README.md" ]
  [ -z "$(ls -A "$TEST_PROJECT/docs/product/README.md")" ]
  refute_grep -q "CREATE  $TEST_PROJECT/docs/product/README.md" "$RACE_OUT"
  grep -qE "(SKIP|ERROR)  $TEST_PROJECT/docs/product/README.md" "$RACE_OUT"
  [ -z "$(find "$TEST_PROJECT/docs/product" -name '.*.tmp.*')" ]
  rm -rf "$SKILL_COPY"
}

@test "never links through a symlink to a directory that appears at the target" {
  local elsewhere="$TEST_PROJECT/elsewhere"
  mkdir "$elsewhere"
  race_readme ln -s "$elsewhere" "$TEST_PROJECT/docs/product/README.md"

  [ -L "$TEST_PROJECT/docs/product/README.md" ]
  [ -z "$(ls -A "$elsewhere")" ]
  refute_grep -q "CREATE  $TEST_PROJECT/docs/product/README.md" "$RACE_OUT"
  grep -qE "(SKIP|ERROR)  $TEST_PROJECT/docs/product/README.md" "$RACE_OUT"
  rm -rf "$SKILL_COPY"
}

@test "the race harness fails fast when init exits before creating its temp file" {
  copy_skill
  printf '#!/usr/bin/env bash\nexit 0\n' > "$SKILL_COPY/scripts/init.sh"
  local start=$SECONDS
  run race_readme true
  [ "$status" -ne 0 ]
  [ $((SECONDS - start)) -lt 15 ]
  rm -rf "$SKILL_COPY"
}

@test "the race harness never blocks on the FIFO when init exits without reading it" {
  copy_skill
  # Creates the temp file the harness waits for, then exits without opening the FIFO.
  cat > "$SKILL_COPY/scripts/init.sh" <<'EOF'
#!/usr/bin/env bash
mkdir -p "$1/docs/product"
touch "$1/docs/product/.README.md.tmp.stub"
sleep 0.2
exit 3
EOF
  local start=$SECONDS
  race_readme true
  [ "$RACE_STATUS" -eq 3 ]
  [ $((SECONDS - start)) -lt 15 ]
  rm -rf "$SKILL_COPY"
}

@test "reports SKIP for existing files" {
  mkdir -p "$TEST_PROJECT/docs/product"
  echo "existing" > "$TEST_PROJECT/docs/product/README.md"

  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [[ "$output" == *"SKIP"* ]]
}

# --- Auto-detection ---

@test "detects project name from package.json" {
  echo '{"name": "my-cool-project", "version": "1.0.0"}' > "$TEST_PROJECT/package.json"

  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive
  [ "$status" -eq 0 ]
  grep -q "my-cool-project" "$TEST_PROJECT/docs/product/README.md"
}

@test "falls back to directory name when no package.json" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive
  [ "$status" -eq 0 ]

  # Should use the temp directory basename (varies per run, just check it was substituted)
  refute_grep -q "{{PROJECT_NAME}}" "$TEST_PROJECT/docs/product/README.md"
}

@test "detects surfaces from apps/ subdirectories" {
  mkdir -p "$TEST_PROJECT/apps/mobile" "$TEST_PROJECT/apps/tv"

  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  # Surfaces are humanized: mobile → "a phone", tv → "a TV"
  grep -q "a phone" "$TEST_PROJECT/docs/product/README.md"
  grep -q "a TV" "$TEST_PROJECT/docs/product/README.md"
}

@test "detects existing feature directories with trailing slash for AGENTS.md" {
  mkdir -p "$TEST_PROJECT/docs/product/features/shared-calendars"
  mkdir -p "$TEST_PROJECT/docs/product/features/event-invitations"

  # Only README and features/ exist, not AGENTS.md — so AGENTS.md gets created
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  grep -q '`shared-calendars/`' "$TEST_PROJECT/docs/product/AGENTS.md"
  grep -q '`event-invitations/`' "$TEST_PROJECT/docs/product/AGENTS.md"
}

# --- Dry run ---

@test "dry run creates no files" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X" --dry-run
  [ "$status" -eq 0 ]
  [ ! -f "$TEST_PROJECT/docs/product/README.md" ]
  [ ! -f "$TEST_PROJECT/docs/product/AGENTS.md" ]
}

@test "dry run reports WOULD CREATE" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X" --dry-run
  [[ "$output" == *"WOULD CREATE"* ]]
}

# --- Error handling ---

@test "fails when no project root given" {
  run "$INIT_SCRIPT"
  [ "$status" -ne 0 ]
}

@test "fails when project root does not exist" {
  run "$INIT_SCRIPT" "/nonexistent/path" --non-interactive
  [ "$status" -ne 0 ]
}

# --- Next steps ---

@test "the printed next steps lead from the constitution to the vision to a PRD in shaping/" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  [[ "$output" == *"docs/product/constitution.md"*"docs/product/vision.md"*"docs/product/shaping/"* ]]
}

# --- Stage directories ---

@test "never overwrites an existing stage AGENTS.md" {
  for stage in ideas shaping features; do
    mkdir -p "$TEST_PROJECT/docs/product/$stage"
    echo "existing $stage guidance" > "$TEST_PROJECT/docs/product/$stage/AGENTS.md"
  done

  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  for stage in ideas shaping features; do
    [ "$(cat "$TEST_PROJECT/docs/product/$stage/AGENTS.md")" = "existing $stage guidance" ]
    [[ "$output" == *"SKIP  $TEST_PROJECT/docs/product/$stage/AGENTS.md"* ]]
  done
}

@test "adds a stage AGENTS.md to an existing stage directory without touching its content" {
  mkdir -p "$TEST_PROJECT/docs/product/ideas"
  echo "an early sketch" > "$TEST_PROJECT/docs/product/ideas/shared-calendars.md"

  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  [ "$(cat "$TEST_PROJECT/docs/product/ideas/shared-calendars.md")" = "an early sketch" ]
  [ -f "$TEST_PROJECT/docs/product/ideas/AGENTS.md" ]
}

@test "dry run creates no stage directories" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X" --dry-run
  [ "$status" -eq 0 ]
  for stage in ideas shaping features; do
    [ ! -e "$TEST_PROJECT/docs/product/$stage" ]
    [[ "$output" == *"WOULD CREATE  $TEST_PROJECT/docs/product/$stage/AGENTS.md"* ]]
  done
}

@test "example features line lists feature directories only" {
  mkdir -p "$TEST_PROJECT/docs/product/features/shared-calendars"
  echo "existing" > "$TEST_PROJECT/docs/product/features/AGENTS.md"

  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  grep -q '`shared-calendars/`' "$TEST_PROJECT/docs/product/AGENTS.md"
  refute_grep -q '`AGENTS.md/`' "$TEST_PROJECT/docs/product/AGENTS.md"
}

@test "re-running after a partial run fills the missing scaffold files and keeps the rest" {
  mkdir -p "$TEST_PROJECT/docs/product"
  echo "kept README" > "$TEST_PROJECT/docs/product/README.md"

  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  [ "$(cat "$TEST_PROJECT/docs/product/README.md")" = "kept README" ]
  [ -f "$TEST_PROJECT/docs/product/AGENTS.md" ]
  for stage in ideas shaping features; do
    [ -f "$TEST_PROJECT/docs/product/$stage/AGENTS.md" ]
  done
}

@test "init prints the OKF index step, and following it leaves a bundle that passes the profile check" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  local step="python3 \"$SCRIPT_DIR/scripts/okf-profile.py\" index docs/product"
  grep -qF "$step" <<< "$output"
  # Scaffolding alone leaves no bundle root, so the profile check fails.
  run bash -c 'cd "$1" && python3 "$2/scripts/okf-profile.py" check docs/product' _ "$TEST_PROJECT" "$SCRIPT_DIR"
  [ "$status" -eq 1 ]
  grep -qF 'there is no index.md' <<< "$output"
  # The printed step, run from the project root, completes the bundle.
  run bash -c 'cd "$1" && eval "$2"' _ "$TEST_PROJECT" "$step"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  grep -qx 'okf_version: "0.3"' "$TEST_PROJECT/docs/product/index.md"
  run bash -c 'cd "$1" && python3 "$2/scripts/okf-profile.py" check docs/product' _ "$TEST_PROJECT" "$SCRIPT_DIR"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
  run bash -c 'cd "$1" && python3 "$2/scripts/open-questions.py" check docs/product' _ "$TEST_PROJECT" "$SCRIPT_DIR"
  [ "$status" -eq 0 ] || { echo "$output" >&2; return 1; }
}

@test "without PyYAML the printed index step exits 2 and writes no bundle root" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  mkdir -p "$TEST_PROJECT/no-yaml"
  echo 'raise ImportError("no PyYAML here")' > "$TEST_PROJECT/no-yaml/yaml.py"
  run bash -c 'cd "$1" && PYTHONPATH="$1/no-yaml" python3 "$2/scripts/okf-profile.py" index docs/product' _ "$TEST_PROJECT" "$SCRIPT_DIR"
  [ "$status" -eq 2 ]
  [ ! -e "$TEST_PROJECT/docs/product/index.md" ]
}

# --- Open-questions register ---

@test "the scaffolded register passes the open-questions check" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  run "$SCRIPT_DIR/scripts/open-questions.py" check "$TEST_PROJECT/docs/product"
  [ "$status" -eq 0 ]
}

@test "never overwrites an existing open-questions.md" {
  mkdir -p "$TEST_PROJECT/docs/product"
  echo "existing register" > "$TEST_PROJECT/docs/product/open-questions.md"

  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  [ "$(cat "$TEST_PROJECT/docs/product/open-questions.md")" = "existing register" ]
  [[ "$output" == *"SKIP  $TEST_PROJECT/docs/product/open-questions.md"* ]]
}

@test "dry run reports the open-questions register without creating it" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X" --dry-run
  [ "$status" -eq 0 ]
  [ ! -e "$TEST_PROJECT/docs/product/open-questions.md" ]
  [[ "$output" == *"WOULD CREATE  $TEST_PROJECT/docs/product/open-questions.md"* ]]
}
