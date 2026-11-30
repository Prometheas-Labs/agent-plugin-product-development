# Project Initialization

## Purpose

Set up the `docs/product/` directory structure for a project that will use the product development lifecycle. This is a one-time step that creates the documentation hierarchy, agent guidance, and the three stage directories.

## What gets created

| File | Purpose |
|------|---------|
| `docs/product/README.md` | Documentation hierarchy, artifact flow, boundary rule, directory structure |
| `docs/product/AGENTS.md` | Agent guidance for organizing product documentation |
| `docs/product/ideas/AGENTS.md` | `ideas/` stage: early sketches with no requirements authority |
| `docs/product/shaping/AGENTS.md` | `shaping/` stage: changes being worked out, including draft PRDs and TRDs |
| `docs/product/features/AGENTS.md` | `features/` stage: ratified changes and shipped feature specs |
| `docs/product/open-questions.md` | Product-wide open questions and the generated index of every open or deferred question (`references/open-questions.md`) |

Each stage directory gets its own `AGENTS.md` that says when agents read the stage and when they stay out. Files that already exist are skipped — the script never overwrites. If any scaffold file is missing, for example after an interrupted run, run the script again: it creates only the missing files. A stage directory that already exists keeps its content and gains an `AGENTS.md` only if it has none.

## Running the script

The initialization script lives at `<skill-dir>/scripts/init.sh`, where `<skill-dir>` is the directory that holds this skill's `SKILL.md`, wherever the plugin is installed. It takes the project root as its argument. It copies no scripts into the project: the other scripts also run from the installed skill, with the project root as the working directory.

### Via agent orchestration

1. Identify the project root directory
2. Read the template files in `templates/` to understand the placeholders
3. Ask the user for values the script cannot auto-detect (see Placeholders below)
4. Run the script with the collected values:

```bash
"<skill-dir>/scripts/init.sh" /path/to/project \
  --project-name "MyProject" \
  --surfaces "mobile,web" \
  --platform-scenario-example "Every invitee sees the event's current time." \
  --surface-scenario-example "Swiping left shows the next day."
```

### Via standalone execution

```bash
"<skill-dir>/scripts/init.sh" /path/to/project
```

The script prompts interactively for any values not provided as arguments.

### Non-interactive mode

```bash
"<skill-dir>/scripts/init.sh" /path/to/project --non-interactive
```

Uses auto-detected and default values without prompting.

## Placeholders

| Placeholder | Source | Fallback |
|-------------|--------|----------|
| `{{PROJECT_NAME}}` | `package.json` name field, then directory name | Directory name |
| `{{SURFACES}}` | Subdirectories under `apps/` | `mobile` |
| `{{SURFACE_LIST_PROSE}}` | Derived from surfaces (e.g., "mobile, web, or tv") | — |
| `{{PLATFORM_SCENARIO_EXAMPLE}}` | Ask user | "An accepted invitation adds the event to the invitee's calendar." |
| `{{SURFACE_SCENARIO_EXAMPLE}}` | Ask user | "Swiping left on the day view shows the next day." |
| `{{SURFACE_SCENARIO_EXAMPLE_FULL}}` | Same as above (full sentence) | — |
| `{{EXAMPLE_FEATURES_LINE}}` | Auto-detected from existing `docs/product/features/` subdirectories | Empty (omitted) |

### What to ask the user

The script auto-detects project name and surfaces. The two values that genuinely need user input are the **example scenarios** — these appear in the README's boundary rule section and should reflect the project's domain:

1. **Platform-level scenario example** — a behavioral statement that holds true regardless of surface. Should reference the project's actual domain, not a generic example.
2. **Surface-specific scenario example** — a behavioral statement that references a specific interaction model (touch gesture, keyboard shortcut, voice command, etc.).

If the user doesn't have examples yet, the defaults are reasonable placeholders that can be edited later.

## Post-initialization

After running the script:

1. Generate the OKF indexes from the project root, both after agent orchestration and after standalone execution. They include the bundle root, `docs/product/index.md`, which declares `okf_version: "0.3"`; without it the profile check fails ([okf-profile.md](okf-profile.md#indexes)). The script prints this step instead of running it, because `okf-profile.py` needs PyYAML and, on a rerun over feature folders written with 0.1.0, must name them with `--pending` ([While modernization is in progress](open-questions.md#while-modernization-is-in-progress)):

   ```bash
   python3 "<skill-dir>/scripts/okf-profile.py" index docs/product
   python3 "<skill-dir>/scripts/okf-profile.py" check docs/product
   ```

   On a project upgrading from 0.1.0, run only `index` here. Its constitution and vision have no front matter until the modernization guide's setup adds it, and its feature folders are still in the 0.1.0 layout, so the check fails until then. After that step, regenerate the indexes and then run the check, both with one `--pending` for each feature folder not yet converted; the front matter moves the constitution and vision into the root index, so the earlier index is stale ([modernization.md](modernization.md#how-it-runs)).

   Run them with a `python3` that has PyYAML: the project's dev shell if it provides one, a virtual environment with PyYAML installed, or `nix-shell -p 'python3.withPackages (ps: [ ps.pyyaml ])'`. Without PyYAML, `okf-profile.py` exits 2 and writes nothing. Setup is unfinished until `docs/product/index.md` exists, even with every scaffold file in place; Workflow Selection resumes it at this step.

2. Review the generated files and adjust wording if needed
3. Run the Product Constitution workflow before the Product Vision workflow
4. Create and approve versioned `docs/product/constitution.md` through the Constitution Grill (use the immutable + supersede evolution strategy)
5. Run the Product Vision workflow before the first PRD
6. Create approved, versioned `docs/product/vision.md` through the Vision Grill (use the immutable + supersede evolution strategy)
7. Draft the first PRD, in `docs/product/shaping/`, only after the Foundation Gate passes

When running the Constitution Grill or Vision Grill, prefer `grill-with-docs` if it is installed. If it is missing, notify the user up front, recommend installing it for doc-aware interrogation, and continue with the built-in fallback only if the user declines installation or asks to proceed.

The constitution is not generated by the initialization script because governance principles require human approval. The vision is not scaffolded because it requires project-specific interrogation through the Vision Grill. These documents are the foundation that all PRDs reference, so they should be written deliberately rather than scaffolded.

The Foundation Gate blocks drafting a PRD, not ideas or shaping. Ideas, discovery and design exploration may happen before it passes, but the first Requirements PRD cannot start until `docs/product/constitution.md` is approved with version metadata and approved, versioned `docs/product/vision.md` exists.
