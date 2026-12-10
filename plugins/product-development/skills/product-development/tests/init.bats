#!/usr/bin/env bats

# Tests for scripts/init.sh — product documentation initialization

SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
INIT_SCRIPT="$SCRIPT_DIR/scripts/init.sh"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../../.." && pwd)"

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

@test "creates docs/product/README.md" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "TestApp"
  [ "$status" -eq 0 ]
  [ -f "$TEST_PROJECT/docs/product/README.md" ]
}

@test "creates docs/product/AGENTS.md" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "TestApp"
  [ "$status" -eq 0 ]
  [ -f "$TEST_PROJECT/docs/product/AGENTS.md" ]
}

@test "creates docs/product/features/ directory" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "TestApp"
  [ "$status" -eq 0 ]
  [ -d "$TEST_PROJECT/docs/product/features" ]
}

# --- Placeholder substitution ---

@test "substitutes project name in README" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "Eirene"
  grep -q "Product documentation for Eirene" "$TEST_PROJECT/docs/product/README.md"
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

@test "substitutes platform scenario example in quotes" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X" \
    --platform-scenario-example "Every event has an organizer."
  grep -q '"Every event has an organizer."' "$TEST_PROJECT/docs/product/README.md"
}

@test "substitutes surface scenario example in quotes" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X" \
    --surface-scenario-example "Double-tap a day to create an event."
  grep -q '"Double-tap a day to create an event."' "$TEST_PROJECT/docs/product/README.md"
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
  grep -q "README.md" "$TEST_PROJECT/docs/product/AGENTS.md"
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

# --- Template completeness ---

@test "no unsubstituted placeholders in README" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X" --surfaces "mobile"
  [ "$status" -eq 0 ]
  refute_grep -q '{{' "$TEST_PROJECT/docs/product/README.md"
}

@test "no unsubstituted placeholders in AGENTS.md" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  refute_grep -q '{{' "$TEST_PROJECT/docs/product/AGENTS.md"
}

# --- Output structure ---

@test "README contains artifact flow section" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  grep -q "## Artifact flow" "$TEST_PROJECT/docs/product/README.md"
  grep -q "PRD (checks constitution and vision alignment)" "$TEST_PROJECT/docs/product/README.md"
}

@test "README contains foundation gate section" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  grep -q "## Foundation gate" "$TEST_PROJECT/docs/product/README.md"
  grep -q "Foundation Gate" "$TEST_PROJECT/docs/product/README.md"
  grep -q 'constitution.md` and `docs/product/vision.md` must exist, be approved, and carry explicit version metadata' "$TEST_PROJECT/docs/product/README.md"
}

@test "README contains boundary rule section" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  grep -q "## Boundary rule" "$TEST_PROJECT/docs/product/README.md"
}

@test "README contains directory structure section" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  grep -q "## Directory structure" "$TEST_PROJECT/docs/product/README.md"
}

@test "AGENTS.md references README" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  grep -q "README.md" "$TEST_PROJECT/docs/product/AGENTS.md"
}

@test "AGENTS.md contains foundation gate and context-map guidance" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  grep -q "Before creating the first feature PRD" "$TEST_PROJECT/docs/product/AGENTS.md"
  grep -q 'confirm `docs/product/constitution.md` exists, is approved, and has version metadata' "$TEST_PROJECT/docs/product/AGENTS.md"
  grep -q 'confirm `docs/product/vision.md` exists, is approved, and has version metadata' "$TEST_PROJECT/docs/product/AGENTS.md"
  grep -q "Constitution Grill" "$TEST_PROJECT/docs/product/AGENTS.md"
  grep -q "CONTEXT-MAP.md" "$TEST_PROJECT/docs/product/AGENTS.md"
  grep -q "docs/product/CONTEXT.md" "$TEST_PROJECT/docs/product/AGENTS.md"
  grep -q "constitution alignment check" "$TEST_PROJECT/docs/product/AGENTS.md"
  grep -q "vision alignment check" "$TEST_PROJECT/docs/product/AGENTS.md"
}

@test "AGENTS.md contains specification evolution section" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  grep -q "Specification evolution" "$TEST_PROJECT/docs/product/AGENTS.md"
}

@test "AGENTS.md references METHODOLOGY.md" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  grep -q "METHODOLOGY.md" "$TEST_PROJECT/docs/product/AGENTS.md"
}

@test "init output directs users through foundation gate" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  grep -q "Foundation Gate" <<< "$output"
  [[ "$output" == *"3. Run the Product Constitution workflow to create approved, versioned docs/product/constitution.md"*"4. Run the Product Vision workflow to create approved, versioned docs/product/vision.md"* ]]
  refute_grep -q "Start your first feature with: docs/product/features/{feature}/PRD.md" <<< "$output"
}

@test "skill references constitution resources and versioned foundation gate" {
  grep -q "references/product-constitution.md" "$SCRIPT_DIR/SKILL.md"
  # The source guide loads only through the constitution reference.
  grep -qF '[source/product-constitution-guide.md](source/product-constitution-guide.md)' "$SCRIPT_DIR/references/product-constitution.md"
  grep -q "load the source guide only for deeper detail" "$SCRIPT_DIR/references/product-constitution.md"
  grep -q "approved, versioned constitution + approved, versioned vision" "$SCRIPT_DIR/SKILL.md"
  grep -q "Missing, unapproved, or unversioned constitution or vision before first PRD" "$SCRIPT_DIR/SKILL.md"
}

@test "requirements reference uses dynamic constitution alignment" {
  grep -q "PASS/RISK/FAIL/N/A" "$SCRIPT_DIR/references/requirements.md"
  grep -q "FAIL against the constitution blocks the PRD" "$SCRIPT_DIR/references/requirements.md"
  grep -q "vision.md.*ratify or migrate" "$SCRIPT_DIR/references/requirements.md"
  refute_grep -q "five constitutional principles" "$SCRIPT_DIR/references/requirements.md"
}

@test "constitution reference routes through source archive and overrides source paths" {
  grep -q "source/product-constitution-guide.md" "$SCRIPT_DIR/references/product-constitution.md"
  grep -q "operational reference overrides source-guide path examples" "$SCRIPT_DIR/references/product-constitution.md"
  grep -q "Check whether \`grill-with-docs\` is installed" "$SCRIPT_DIR/references/product-constitution.md"
  grep -q "without overwriting \`docs/product/constitution.md\`" "$SCRIPT_DIR/references/product-constitution.md"
}

@test "downstream workflows preserve constitution and vision alignment" {
  grep -q "docs/product/constitution.md" "$SCRIPT_DIR/references/user-stories.md"
  grep -q "docs/product/vision.md" "$SCRIPT_DIR/references/user-stories.md"
  grep -q "Constitutional constraints and approved vision intent are preserved" "$SCRIPT_DIR/references/user-stories.md"
  grep -q "docs/product/constitution.md" "$SCRIPT_DIR/references/bdd-scenarios.md"
  grep -q "docs/product/vision.md" "$SCRIPT_DIR/references/bdd-scenarios.md"
  grep -q "Constitutional behaviors have coverage" "$SCRIPT_DIR/references/bdd-scenarios.md"
  grep -q "the foundation documents:\*\* the approved constitution and vision, with their versions" "$SCRIPT_DIR/references/implementation-handoff.md"
  grep -q "| TRD | Approved PRD, constitution, vision" "$SCRIPT_DIR/references/requirements.md"
}

# --- Stage directories ---

@test "scaffolds ideas, shaping and features stages with an AGENTS.md in each" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  for stage in ideas shaping features; do
    [ -d "$TEST_PROJECT/docs/product/$stage" ]
    [ -f "$TEST_PROJECT/docs/product/$stage/AGENTS.md" ]
  done
}

@test "each stage AGENTS.md states its authority and when agents read it or stay out" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  for stage in ideas shaping features; do
    grep -q "^## Authority" "$TEST_PROJECT/docs/product/$stage/AGENTS.md"
    grep -q "^## When to read" "$TEST_PROJECT/docs/product/$stage/AGENTS.md"
    grep -q "^## When to stay out" "$TEST_PROJECT/docs/product/$stage/AGENTS.md"
    refute_grep -q '{{' "$TEST_PROJECT/docs/product/$stage/AGENTS.md"
  done
  grep -q "no requirements authority" "$TEST_PROJECT/docs/product/ideas/AGENTS.md"
  grep -q "idea discovery" "$TEST_PROJECT/docs/product/ideas/AGENTS.md"
  grep -q "ADRs and contracts" "$TEST_PROJECT/docs/product/shaping/AGENTS.md"
  grep -q "promotion PR" "$TEST_PROJECT/docs/product/shaping/AGENTS.md"
  grep -q "Code alone never admits a spec" "$TEST_PROJECT/docs/product/features/AGENTS.md"
}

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

# --- Workflow names ---

@test "Foundation Stage is renamed to the Foundation workflow" {
  grep -q "^| Foundation workflow |" "$SCRIPT_DIR/SKILL.md"
  refute_grep -rq "Foundation Stage" "$SCRIPT_DIR/SKILL.md" "$SCRIPT_DIR/references" "$SCRIPT_DIR/templates" "$SCRIPT_DIR/docs" "$SCRIPT_DIR/scripts" "$REPO_ROOT/plugins/product-development/README.md"
}

@test "workflow references use workflow names and nothing links the old phase names" {
  [ -f "$SCRIPT_DIR/references/requirements.md" ]
  [ -f "$SCRIPT_DIR/references/user-stories.md" ]
  [ -f "$SCRIPT_DIR/references/bdd-scenarios.md" ]
  [ ! -e "$SCRIPT_DIR/references/phase-2-requirements.md" ]
  [ ! -e "$SCRIPT_DIR/references/phase-3-user-stories.md" ]
  [ ! -e "$SCRIPT_DIR/references/phase-4-scenarios.md" ]
  run grep -rnE 'phase-[234]-(requirements|user-stories|scenarios)' "$REPO_ROOT" --exclude-dir=.git --exclude=init.bats
  [ "$status" -eq 1 ]
}

# --- Glossary and ADR ---

@test "glossary exists, SKILL.md links it, and the root context map points to it" {
  [ -f "$SCRIPT_DIR/CONTEXT.md" ]
  grep -q "^## Language" "$SCRIPT_DIR/CONTEXT.md"
  grep -q "^\*\*Foundation Gate\*\*:" "$SCRIPT_DIR/CONTEXT.md"
  grep -q "^\*\*Stage\*\*:" "$SCRIPT_DIR/CONTEXT.md"
  grep -q "(CONTEXT.md)" "$SCRIPT_DIR/SKILL.md"
  [ -f "$REPO_ROOT/CONTEXT-MAP.md" ]
  grep -q "plugins/product-development/skills/product-development/CONTEXT.md" "$REPO_ROOT/CONTEXT-MAP.md"
}

@test "ADR records that stage directories carry authority" {
  [ -f "$REPO_ROOT/docs/adr/0001-stage-directories-carry-authority.md" ]
  grep -q "The path settles authority, not every lifecycle state" "$REPO_ROOT/docs/adr/0001-stage-directories-carry-authority.md"
  grep -q "Ratified and Shipped share a path" "$REPO_ROOT/docs/adr/0001-stage-directories-carry-authority.md"
  refute_grep -q "a change's state will come from its path" "$REPO_ROOT/docs/adr/0001-stage-directories-carry-authority.md"
}

# --- Stage guidance ---

@test "README and AGENTS.md describe the three stages and the promotion rule" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  for file in README.md AGENTS.md; do
    grep -q '`ideas/`' "$TEST_PROJECT/docs/product/$file"
    grep -q '`shaping/`' "$TEST_PROJECT/docs/product/$file"
    grep -q '`features/`' "$TEST_PROJECT/docs/product/$file"
    grep -q "promotion PR" "$TEST_PROJECT/docs/product/$file"
    grep -q "Code alone never admits a spec" "$TEST_PROJECT/docs/product/$file"
  done
  grep -q "## Stages" "$TEST_PROJECT/docs/product/README.md"
}

@test "skill and methodology describe the three stages and the promotion rule" {
  for file in "$SCRIPT_DIR/SKILL.md" "$SCRIPT_DIR/docs/METHODOLOGY.md"; do
    grep -q '`ideas/`' "$file"
    grep -q '`shaping/`' "$file"
    grep -q '`features/`' "$file"
    grep -q "promotion PR" "$file"
    grep -q "Code alone never admits a spec" "$file"
  done
}

@test "Foundation Gate blocks PRD drafting, not ideas or shaping" {
  grep -q "The Foundation Gate blocks drafting a PRD, not ideas or shaping" "$SCRIPT_DIR/SKILL.md"
  grep -q "blocks drafting a PRD, not ideas or shaping" "$SCRIPT_DIR/templates/README.md.tmpl"
  grep -q "blocks drafting a PRD, not ideas or shaping" "$SCRIPT_DIR/templates/AGENTS.md.tmpl"
}

@test "skill links the idea discovery and spike reference" {
  grep -q "references/idea-discovery-and-spikes.md" "$SCRIPT_DIR/SKILL.md"
  grep -q "## Idea discovery" "$SCRIPT_DIR/references/idea-discovery-and-spikes.md"
  grep -q "## Spikes" "$SCRIPT_DIR/references/idea-discovery-and-spikes.md"
  grep -q "## Decision ledger" "$SCRIPT_DIR/references/idea-discovery-and-spikes.md"
  grep -q "never in \`docs/product/\`" "$SCRIPT_DIR/references/idea-discovery-and-spikes.md"
}

# --- Generic examples ---

@test "user stories reference takes personas from the PRD" {
  grep -q "Take personas from the PRD" "$SCRIPT_DIR/references/user-stories.md"
  refute_grep -q "Common .* personas" "$SCRIPT_DIR/references/user-stories.md"
}

@test "requirements reference points to the skill's structure instead of a project's feature folders" {
  refute_grep -q "## Existing Examples" "$SCRIPT_DIR/references/requirements.md"
  refute_grep -qE 'docs/product/features/[a-z]' "$SCRIPT_DIR/references/requirements.md"
}

# --- Workflow hand-offs ---

@test "brainstorming saves the design to shaping and returns control to the product skill" {
  grep -q 'save the approved design as the change.s shaping document in `docs/product/shaping/{feature}--{change}/`, then return control to this skill' "$SCRIPT_DIR/SKILL.md"
  # The override ends at returning control; implementation planning belongs
  # to the implementation workflow, never to this skill.
  grep -q 'The override ends there: this skill never invokes `writing-plans`' "$SCRIPT_DIR/SKILL.md"
  refute_grep -q 'before the change is ratified' "$SCRIPT_DIR/SKILL.md"
}

@test "a missing foundation document triggers the Foundation workflow only at PRD drafting" {
  grep -q "A missing foundation document does not trigger this workflow during ideas, discovery, design or other shaping work" "$SCRIPT_DIR/SKILL.md"
  grep -q "The user asks to create, update or approve foundation documents: the constitution or the vision" "$SCRIPT_DIR/SKILL.md"
  refute_grep -qi "product-anchor\|anchor doc" "$SCRIPT_DIR/SKILL.md"
  grep -q "Further foundation document types" "$SCRIPT_DIR/SKILL.md"
}

@test "promotion moves each change into its own directory and stops on a collision" {
  local promotion stop
  promotion=$(sed -n '/^## 1\. Prepare the promotion PR$/,/^## 2\./p' "$SCRIPT_DIR/references/ratification.md")
  [ -n "$promotion" ]
  grep -q 'moves the change.s approved documents from `docs/product/shaping/{feature}--{change}/` into `docs/product/features/{feature}/changes/{change}/`' <<< "$promotion"
  grep -qF 'If the change is named `archive` (reserved for the change archive), `features/{feature}/changes/{change}/` already exists' <<< "$promotion"
  grep -q "stop and ask the maintainer. Never overwrite a ratified document during promotion" <<< "$promotion"
  refute_grep -q "provisional" <<< "$promotion"
  # The router keeps the overwrite hazard as a stop condition, linked to the check.
  stop=$(sed -n '/^## Stop Conditions$/,/^## Context and Scripts$/p' "$SCRIPT_DIR/SKILL.md")
  grep -qF 'the promotion move would overwrite a ratified document ([ratification.md](references/ratification.md#1-prepare-the-promotion-pr)): never overwrite during promotion' <<< "$stop"
}

@test "surface-specific scenarios are written before promotion and listed in the promotion PR" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  grep -q 'surface-specific scenarios under `apps/{surface}/docs/features/{feature}/scenarios/` before promotion' "$TEST_PROJECT/docs/product/AGENTS.md"
  grep -q "lists each app-local scenario file it adds or changes" "$TEST_PROJECT/docs/product/AGENTS.md"
  refute_grep -q "Surface-specific scenarios and step definitions are created during implementation" "$TEST_PROJECT/docs/product/AGENTS.md"
  grep -q "lists each app-local scenario file" "$SCRIPT_DIR/SKILL.md"
  grep -q "before promotion" "$SCRIPT_DIR/references/bdd-scenarios.md"

  # In the generated README's artifact flow, platform and surface scenarios
  # come together, before the promotion PR.
  local readme="$TEST_PROJECT/docs/product/README.md" platform surface promotion
  platform=$(grep -n "^Platform Scenarios" "$readme" | cut -d: -f1)
  surface=$(grep -n "^Surface Scenarios" "$readme" | cut -d: -f1)
  promotion=$(grep -n "^Promotion PR" "$readme" | cut -d: -f1)
  [ -n "$platform" ] && [ -n "$surface" ] && [ -n "$promotion" ]
  [ "$surface" -eq $((platform + 2)) ]
  [ "$surface" -lt "$promotion" ]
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

@test "the setup guide gives the placeholders and never sends the agent to read every template" {
  local guide="$SCRIPT_DIR/references/initialization.md" steps
  refute_grep -qi 'read the template files' "$guide"
  refute_grep -qiE 'read (all|every|each) (of the )?templates?' "$guide"
  steps=$(sed -n '/^### Via agent orchestration$/,/^### Via standalone execution$/p' "$guide")
  [ -n "$steps" ]
  grep -qF 'Take the placeholders from the [Placeholders](#placeholders) table below; do not read the templates to find them' <<< "$steps"
  grep -q 'The script renders every template and auto-detects the project name and surfaces' <<< "$steps"
  grep -q 'Read a template only when the work customizes it' <<< "$steps"
  # The table it points to lists every placeholder the templates use.
  local placeholder placeholders table
  placeholders=$(grep -rhoE '\{\{[A-Z_]+\}\}' "$SCRIPT_DIR/templates" | sort -u)
  [ -n "$placeholders" ] || { echo "found no placeholders in the templates" >&2; return 1; }
  # The whole Placeholders section, up to the next H2; each placeholder in a row's first cell.
  table=$(awk '/^## Placeholders$/ { on = 1; next } on && /^ ? ? ?##([ \t]|$)/ { exit } on' "$guide" | grep '^|')
  [ -n "$table" ]
  for placeholder in $placeholders; do
    cut -d'|' -f2 <<< "$table" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | grep -qxF "\`$placeholder\`" || { echo "placeholder table misses $placeholder" >&2; return 1; }
  done
  # The resume rule for a missing bundle root stays visible in the router.
  grep '^| Project Setup |' "$SCRIPT_DIR/SKILL.md" | grep -qF 'If only `docs/product/index.md` is missing, Setup stopped before index generation'
}

@test "agent and standalone setup both generate the OKF indexes before Project Setup is done" {
  local setup post
  setup=$(grep '^| Project Setup |' "$SCRIPT_DIR/SKILL.md")
  grep -qF 'python3 "<skill-dir>/scripts/okf-profile.py" index docs/product' <<< "$setup"
  grep -qF '`docs/product/index.md` — the OKF bundle root' "$SCRIPT_DIR/references/initialization.md"
  post=$(sed -n '/^## Post-initialization/,/^When running the Constitution Grill/p' "$SCRIPT_DIR/references/initialization.md")
  grep -qF 'python3 "<skill-dir>/scripts/okf-profile.py" index docs/product' <<< "$post"
  grep -q "both after agent orchestration and after standalone execution" <<< "$post"
}

@test "Project Setup skips only when every scaffold file exists" {
  local setup resume
  setup=$(grep '^| Project Setup |' "$SCRIPT_DIR/SKILL.md")
  grep -q "Skip only when every scaffold file exists" <<< "$setup"
  refute_grep -q 'Skip if `docs/product/README.md` already exists' <<< "$setup"
  grep -qE '^\| Project Setup \| No `docs/product/` directory, any scaffold file missing ' "$SCRIPT_DIR/SKILL.md"
  # The scaffold manifest and the re-run case live in the setup guide.
  resume=$(sed -n '/^### When Setup runs, and how it resumes$/,/^## Running the script$/p' "$SCRIPT_DIR/references/initialization.md")
  [ -n "$resume" ]
  grep -q "Skip it only when every scaffold file exists" <<< "$resume"
  grep -qF 're-run `"<skill-dir>/scripts/init.sh" .` from the project root' <<< "$resume"
  for file in README.md AGENTS.md ideas/AGENTS.md shaping/AGENTS.md features/AGENTS.md open-questions.md; do
    grep -qF "docs/product/$file" <<< "$resume"
  done
}

@test "a missing bundle root leaves Project Setup unfinished, resumed at index generation" {
  local setup post
  # Scaffolding writes all six scaffold files before the index step, and
  # without PyYAML the index step exits 2 and writes no bundle root.
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  grep -qF "Project Setup is unfinished until docs/product/index.md exists" <<< "$output"
  grep -qF "needs a python3 with PyYAML" <<< "$output"
  mkdir -p "$TEST_PROJECT/no-yaml"
  echo 'raise ImportError("no PyYAML here")' > "$TEST_PROJECT/no-yaml/yaml.py"
  run bash -c 'cd "$1" && PYTHONPATH="$1/no-yaml" python3 "$2/scripts/okf-profile.py" index docs/product' _ "$TEST_PROJECT" "$SCRIPT_DIR"
  [ "$status" -eq 2 ]
  [ ! -e "$TEST_PROJECT/docs/product/index.md" ]
  for file in README.md AGENTS.md ideas/AGENTS.md shaping/AGENTS.md features/AGENTS.md open-questions.md; do
    [ -f "$TEST_PROJECT/docs/product/$file" ]
  done
  # So the skip condition and the route count the bundle root too.
  setup=$(grep '^| Project Setup |' "$SCRIPT_DIR/SKILL.md")
  grep -qF 'and so does the bundle root, `docs/product/index.md`' <<< "$setup"
  grep -qF 'If only `docs/product/index.md` is missing, Setup stopped before index generation' <<< "$setup"
  grep -qF 'resume there with a `python3` that has PyYAML ([post-initialization](references/initialization.md#post-initialization))' <<< "$setup"
  grep -qE '^\| Project Setup \| No `docs/product/` directory, any scaffold file missing \(.*\), or no bundle root \(`docs/product/index.md`\)' "$SCRIPT_DIR/SKILL.md"
  # The setup reference says how to get a Python with PyYAML, never Homebrew.
  post=$(sed -n '/^## Post-initialization/,/^When running the Constitution Grill/p' "$SCRIPT_DIR/references/initialization.md" | tr -s '\n ' '  ')
  grep -qF "nix-shell -p 'python3.withPackages (ps: [ ps.pyyaml ])'" <<< "$post"
  grep -qF 'Setup is unfinished until `docs/product/index.md` exists' <<< "$post"
  refute_grep -qi 'brew' "$SCRIPT_DIR/references/initialization.md" "$SCRIPT_DIR/SKILL.md" "$INIT_SCRIPT"
}

@test "changes to ratified specs go through shaping and promotion, not in-place edits" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  for file in "$TEST_PROJECT/docs/product/AGENTS.md" "$SCRIPT_DIR/docs/METHODOLOGY.md" "$SCRIPT_DIR/SKILL.md" \
      "$SCRIPT_DIR/references/requirements.md" "$REPO_ROOT/plugins/product-development/README.md"; do
    # Join wrapped lines so a sentence matches wherever it breaks.
    local text
    text=$(tr -s '\n ' '  ' < "$file")
    grep -q "A change to requirements, stories or scenarios is drafted in [^ ]*shaping/[^ ]* and ratified by a promotion PR" <<< "$text"
    grep -q "edits that don't change meaning (typos, links, clarifications) go directly into ratified documents" <<< "$text"
  done
  refute_grep -q "update in place and append" "$TEST_PROJECT/docs/product/AGENTS.md"
  refute_grep -q "update the document in place" "$SCRIPT_DIR/references/requirements.md"
  refute_grep -q "updated in place with a changelog" "$REPO_ROOT/plugins/product-development/README.md"
  refute_grep -q "^Update in place when" "$SCRIPT_DIR/docs/METHODOLOGY.md"
  refute_grep -q "Edit the document directly" "$SCRIPT_DIR/docs/METHODOLOGY.md"
}

@test "the handoff gives implementation the ratified platform and app-local scenarios" {
  local handoff="$SCRIPT_DIR/references/implementation-handoff.md"
  grep -q 'one link per whole-file entry in the change.s deltas' "$handoff"
  grep -q 'the app-local scenario files the promotion PR listed' "$handoff"
  grep -q 'Resolve an app-local scenario file the same way, `git show <merge-sha>:<path>`' "$handoff"
  grep -qF '| [implementation-handoff.md](references/implementation-handoff.md), ' <<< "$(grep '^| Implementation |' "$SCRIPT_DIR/SKILL.md")"
}

@test "every spike ledger decision lands in one of four destinations before the ledger is deleted" {
  grep -q "every recorded decision moves to one of four destinations" "$SCRIPT_DIR/references/idea-discovery-and-spikes.md"
  grep -q "Delete the ledger only after every entry has landed" "$SCRIPT_DIR/references/idea-discovery-and-spikes.md"
  refute_grep -q "Dropped, with the maintainer" "$SCRIPT_DIR/references/idea-discovery-and-spikes.md"
}

# --- Open-questions register ---

@test "scaffolds docs/product/open-questions.md as the open-questions register with index markers" {
  run "$INIT_SCRIPT" "$TEST_PROJECT" --non-interactive --project-name "X"
  [ "$status" -eq 0 ]
  local register="$TEST_PROJECT/docs/product/open-questions.md"
  [ -f "$register" ]
  [ "$(head -1 "$register")" = "---" ]
  grep -q "^type: open-questions$" "$register"
  grep -q "^title: " "$register"
  grep -q "^description: " "$register"
  grep -q "^status: " "$register"
  grep -qF '| ID | Question | Blocking level | Blocks | Resolution | Deferred to | Approval |' "$register"
  grep -q "open-questions index: begin" "$register"
  grep -q "open-questions index: end" "$register"
  refute_grep -q '{{' "$register"
  [[ "$output" == *"CREATE  $register"* ]]
}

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
