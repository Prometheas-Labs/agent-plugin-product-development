#!/usr/bin/env bats

# Tests for the vision anatomy: a core vision of six parts, companion
# documents linked from it, the "Decided" label, the market-context research
# note outline, the Vision Grill's steering of companion material, and the
# guidance for splitting an existing vision.

SCRIPT_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
REF="$SCRIPT_DIR/references/product-vision.md"
TMPL="$SCRIPT_DIR/templates/documents/vision.md.tmpl"

CORE_PARTS=(
  "Spirit"
  "Who it is for"
  "Problems it solves"
  "Principles"
  "North-star metric"
  "What the product is not"
)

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

# Prints the body of one `## ` section of the reference. A `## ` line inside
# a fenced block, such as an outline, does not end the section.
section() {
  awk -v h="## $1" '
    /^(```|~~~)/ { fence = !fence }
    !fence && $0 == h { on = 1; next }
    on && !fence && /^## / { exit }
    on
  ' "$REF"
}

@test "the reference names the six core parts" {
  core="$(section "Core vision")"
  [ -n "$core" ]
  for part in "${CORE_PARTS[@]}"; do
    grep -qF "**$part**" <<< "$core" || { echo "missing core part: $part" >&2; return 1; }
  done
}

@test "the reference drops the eleven-part anatomy and the open-questions part" {
  refute_grep -F "Vision document anatomy" "$REF"
  refute_grep -F "Open questions and assumptions:" "$REF"
  refute_grep -F "Architecture vision:" "$REF"
  refute_grep -F "Experience vision by surface:" "$REF"
}

@test "the reference sends the vision's open questions to the register" {
  core="$(section "Core vision")"
  grep -qF "docs/product/open-questions.md" <<< "$core"
  grep -qF "no Open Questions section" <<< "$core"
}

@test "the companion table gives every moved part its home" {
  companions="$(section "Companion documents")"
  [ -n "$companions" ]
  grep -qF '| Ship order and conditions | `roadmap.md`, OKF type `delivery-plan` |' <<< "$companions"
  grep -qF '| Market context, positioning, segments, competitors | `research/`, OKF type `research-note` |' <<< "$companions"
  grep -qF '| Experience by surface, multi-surface philosophy, architecture direction |' <<< "$companions"
  grep -qF '| Business goals and constraints |' <<< "$companions"
  grep -qF '| Open questions | The open-questions register, `docs/product/open-questions.md` |' <<< "$companions"
}

@test "companions use type vision with the tag companion" {
  companions="$(section "Companion documents")"
  grep -qF 'type `vision` with the tag `companion`' <<< "$companions"
  grep -qF -- '- companion' <<< "$companions"
  grep -qF 'linked from the vision' <<< "$companions"
}

@test "the reference defines the Decided label and keeps provenance out of the vision" {
  decided="$(section "The Decided label")"
  [ -n "$decided" ]
  grep -qF '**Decided:**' <<< "$decided"
  grep -qiF 'aspiration' <<< "$decided"
  grep -qF 'Provenance' <<< "$decided"
  grep -qF 'research notes, not in the vision' <<< "$decided"
}

@test "the reference outlines a market-context research note" {
  market="$(section "Market context research note")"
  [ -n "$market" ]
  grep -qF 'type: research-note' <<< "$market"
  for heading in "## Segments" "## Positioning" "## Competitive alternatives" \
      "## Purchase blockers" "## Go-to-market assumptions" "## Sources"; do
    grep -qF "$heading" <<< "$market" || { echo "missing outline heading: $heading" >&2; return 1; }
  done
}

@test "research notes are dated, superseded rather than edited, and not scaffolded" {
  market="$(section "Market context research note")"
  grep -qF 'research/YYYY-MM-DD-' <<< "$market"
  grep -qF 'Supersedes:' <<< "$market"
  grep -qF 'not scaffolded' <<< "$market"
}

@test "the market-context note states its boundaries against the other documents" {
  market="$(section "Market context research note")"
  grep -qF 'constitution' <<< "$market"
  grep -qiF 'feature specs keep behavior' <<< "$market"
  grep -qF 'roadmap.md' <<< "$market"
}

@test "the Vision Grill steers companion material to its own documents" {
  grill="$(section "Vision Grill workflow")"
  grep -qF 'Steer material' <<< "$grill"
  grep -qF 'companion' <<< "$grill"
  grep -qF 'research note' <<< "$grill"
  grep -qF 'open-questions register' <<< "$grill"
}

@test "the reference covers splitting an existing vision and approving it as a new version" {
  split="$(section "Splitting an existing vision")"
  [ -n "$split" ]
  for part in "Executive vision statement" "Experience vision by surface" \
      "Architecture vision" "Business goals and constraints" "Open questions and assumptions"; do
    grep -qF "$part" <<< "$split" || { echo "split guidance misses: $part" >&2; return 1; }
  done
  grep -qF 'new version' <<< "$split"
  grep -qF 'visions/' <<< "$split"
}

@test "the vision template carries OKF front matter for the vision" {
  [ -f "$TMPL" ]
  bundle="$BATS_TEST_TMPDIR/product"
  mkdir -p "$bundle"
  cp "$TMPL" "$bundle/vision.md"
  # Validate with the OKF profile's own loader and checker, which reject
  # duplicate keys and non-string values.
  PYTHONDONTWRITEBYTECODE=1 python3 - "$SCRIPT_DIR/scripts/okf-profile.py" "$bundle" <<'PYCHECK'
import importlib.util, sys
from pathlib import Path
spec = importlib.util.spec_from_file_location("okf_profile", sys.argv[1])
okf = importlib.util.module_from_spec(spec)
spec.loader.exec_module(okf)
bundle = Path(sys.argv[2])
vision = bundle / "vision.md"
problems = okf.check_document(bundle, vision)
assert problems == [], problems
data = okf.front_matter(vision)
assert data.get("type") == "vision", data
assert "companion" not in (data.get("tags") or []), data
# The checker this test relies on refuses what a bare YAML parse accepts.
text = vision.read_text(encoding="utf-8")
vision.write_text(text.replace("type: vision\n", "type: vision\ntype: vision\n", 1), encoding="utf-8")
assert any("repeats the key" in p for p in okf.check_document(bundle, vision))
vision.write_text(text.replace("description: ", "description: 42 #", 1), encoding="utf-8")
assert any("description is not a string" in p for p in okf.check_document(bundle, vision))
PYCHECK
}

@test "the vision template links the approved snapshot apart from what it supersedes" {
  grep -q '^Supersedes: ' "$TMPL"
  grep '^Snapshot: ' "$TMPL" | grep -qF 'visions/vision-v'
  versioning="$(section "Versioning and approval")"
  grep -q '^Snapshot: ' <<< "$versioning"
}

@test "the vision template marks its companion links as examples kept only when their targets exist" {
  companions="$(awk '/^## Companion documents/ { on = 1; next } on' "$TMPL")"
  grep -qiF 'example' <<< "$companions"
  grep -qF 'only when its target exists' <<< "$companions"
}

@test "creating a snapshot rebases its relative links" {
  versioning="$(section "Versioning and approval")"
  grep -qiF 'rebase' <<< "$versioning"
  grep -qF '../research/' <<< "$versioning"
  # A manual step: snapshots are history and no script checks their links.
  grep -qF 'manual step' <<< "$versioning"
  refute_grep -qF 'refuses a snapshot link' <<< "$versioning"
  grep -qiF 'rebase' "$SCRIPT_DIR/references/product-constitution.md"
  grep -qF 'manual step' "$SCRIPT_DIR/references/product-constitution.md"
}

@test "a snapshot is marked deprecated, as the OKF profile requires for history" {
  versioning="$(section "Versioning and approval")"
  grep -qF '`status` to `deprecated`' <<< "$versioning"
  grep -qF '`status` to `deprecated`' "$SCRIPT_DIR/references/product-constitution.md"
}

@test "splitting a vision redirects live question links to the register and regenerates the index" {
  split="$(section "Splitting an existing vision")"
  grep -qF 'vision.md#oq-' <<< "$split"
  grep -qF 'python3 "<skill-dir>/scripts/open-questions.py" index' <<< "$split"
}

@test "splitting a vision keeps or reclassifies each moved row's Blocks target and rebases its links" {
  split="$(section "Splitting an existing vision" | tr -s '\n ' '  ')"
  grep -qF 'Blocks' <<< "$split"
  grep -qF '`this document`' <<< "$split"
  grep -qF '`vision.md`' <<< "$split"
  grep -qiF 'rebase' <<< "$split"
}

@test "a PRD or TRD links only the market evidence relevant to its change" {
  market="$(section "Market context research note")"
  grep -qF 'A PRD or TRD' <<< "$market"
  grep -qF 'general market context' <<< "$market"
}

@test "the PRD gate checks the north-star metric" {
  req="$SCRIPT_DIR/references/requirements.md"
  grep -F '**Vision Alignment**' "$req" | grep -qF 'north-star metric'
  grep -F 'Vision alignment is explicit' "$req" | grep -qF 'north-star metric'
}

@test "the generated agent guidance routes evidence to research notes and direction questions to the register" {
  agents="$SCRIPT_DIR/templates/AGENTS.md.tmpl"
  refute_grep -F 'vision/research synthesis' "$agents"
  grep -qF 'in research notes under `./research/`' "$agents"
  grep -qF 'direction in `./open-questions.md`' "$agents"
}

@test "the vision template has the six core parts and nothing else" {
  headings="$(grep '^## ' "$TMPL" | sed 's/^## //')"
  expected="$(printf '%s\n' "${CORE_PARTS[@]}" "Companion documents")"
  [ "$headings" = "$expected" ] || { echo "got headings:" >&2; echo "$headings" >&2; return 1; }
}

@test "the vision template carries approval metadata and no open-questions section" {
  grep -q '^Version: ' "$TMPL"
  grep -q '^Approved: ' "$TMPL"
  refute_grep -i 'open questions' "$TMPL"
}

@test "the vision template shows the Decided label and links its companions" {
  grep -qF '**Decided:**' "$TMPL"
  grep -qF 'roadmap.md' "$TMPL"
  grep -qF 'research/' "$TMPL"
}

@test "SKILL.md routes to the vision reference, which names the vision template" {
  grep -qF '](references/product-vision.md)' "$SCRIPT_DIR/SKILL.md"
  grep -qF 'Template: `templates/documents/vision.md.tmpl`' "$SCRIPT_DIR/references/product-vision.md"
  grep -qF '`templates/documents/vision.md.tmpl`' "$SCRIPT_DIR/references/initialization.md"
}

@test "requirements check vision alignment against the core and its companions" {
  joined "$SCRIPT_DIR/references/requirements.md" | grep -qF 'what the product is not'
  refute_grep -F 'relevant surface vision' "$SCRIPT_DIR/references/requirements.md"
}

@test "the open-questions reference no longer gives the vision as a home for questions" {
  refute_grep -F 'such as a question in the vision' "$SCRIPT_DIR/references/open-questions.md"
}

@test "the open-questions reference keeps live questions out of immutable research notes" {
  oq="$SCRIPT_DIR/references/open-questions.md"
  refute_grep -F 'such as a question in a research note' "$oq"
  joined "$oq" | grep -qF 'hold no live questions'
  joined "$oq" | grep -qF "a question about a research note's evidence goes in the register"
}

@test "the generated README shows where the delivery plan, research notes and companions live" {
  readme="$SCRIPT_DIR/templates/README.md.tmpl"
  grep -qF 'roadmap.md' "$readme"
  grep -qF 'research/' "$readme"
  grep -qF 'vision-{topic}.md' "$readme"
}
