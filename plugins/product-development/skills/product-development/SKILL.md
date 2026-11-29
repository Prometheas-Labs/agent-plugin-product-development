---
name: product-development
description: "Use when the user asks to create a feature, write a PRD or TRD, add user stories, write scenarios, create acceptance criteria, capture an idea, shape a change, run a spike, promote a change, plan implementation, initialize product docs, set up product documentation, create, approve, amend, or validate a Product Constitution, run the Constitution Grill, create or maintain Product Vision, run a Vision Grill, or work anywhere in the product development lifecycle from project setup through implementation planning."
---

# Product Development Lifecycle

Guide features through the product development lifecycle from idea to implementation plan. Each workflow produces specific artifacts that feed into the next. Workflow transitions are gated by human review, with optional automated review passes.

The skill's glossary is [CONTEXT.md](CONTEXT.md). Use its terms exactly, in conversation and in the documents you write. A word listed under _Avoid_ must not be used as a name for that entry's concept; it stays correct when it names something else, such as the PRD or an implementation plan.

## Lifecycle Map

```
[Project Setup]                              ← one-time setup (scripts/init.sh)
  ↓
Foundation workflow
  ├─ Product Constitution approval
  ├─ Product Vision workflow (Vision Grill)
  ├─ additional product-anchor workflows (planned extension point)
  └─ Foundation Gate: approved, versioned constitution + approved, versioned vision before first PRD
  ↓
Discovery and Design                  ← idea discovery first; design saved in shaping/
  ↓  [human approves design]
Requirements                          ← drafted in shaping/, after the Foundation Gate
  ├─ PRD  [human approves before TRD]
  └─ TRD  [human approves PRD + TRD]  → optional review pass
  ↓
User Stories                          ← drafted in shaping/
  ↓  [human approves stories]         → optional review pass
BDD Scenarios                         ← drafted in shaping/
  ↓  [human approves scenarios]       → optional review pass
Promotion                             ← promotion PR moves the change into features/
  ↓  [maintainer merges = ratification]
Implementation Planning               ← idea discovery first; plans from features/
```

The Foundation Gate blocks drafting a PRD, not ideas or shaping. The default order is still to establish the foundation documents first. Later PRDs must check constitution and vision alignment before proceeding.

## Stages

A stage is a category of authority for product documents, shown by the directory a document sits in. Read a document's authority from its path, never from a status field.

| Stage | Holds | Agents treat it as |
|-------|-------|--------------------|
| `docs/product/ideas/` | Early sketches nobody is shaping yet | No requirements authority. Read an idea only when the task names it, or through idea discovery. |
| `docs/product/shaping/` | Changes being worked out: shaping documents and draft PRDs, TRDs, stories and scenarios | Tentative context for work on that feature. ADRs and contracts that a shaping document links keep their own authority. |
| `docs/product/features/` | Ratified changes and shipped feature specs | Requirements |

Rules:

- The maintainer moves an idea to `shaping/` when they start shaping it.
- The Foundation Gate blocks drafting a PRD, not ideas or shaping.
- A PRD is drafted in `shaping/`. Merging the change's promotion PR ratifies the change and moves it into `features/`.
- Code alone never admits a spec to `features/`. Behavior that exists only in code enters through `shaping/` or `ideas/`.
- Each stage directory has an `AGENTS.md` that says when agents read it and when they stay out.

Before a design or plan, run idea discovery: a subagent reads `ideas/` and reports any idea that enables, conflicts with or overlaps the work. Spikes answer shaping questions and keep a decision ledger when run unattended. Consult `references/idea-discovery-and-spikes.md` for both.

## Workflows

### Project Setup

**Trigger:** The project does not yet have a `docs/product/` directory or is missing one of the scaffold files listed under Output, or the user asks to "initialize product docs" or "set up product documentation."

**Process:** Run the initialization script (`scripts/init.sh`) to scaffold the documentation structure, including the three stage directories. The script uses templates with placeholders, auto-detects project context (name, surfaces), and prompts the user for domain-specific values. Consult `references/initialization.md` for the full workflow.

**Output:**
- `docs/product/README.md` — documentation hierarchy and boundary rules
- `docs/product/AGENTS.md` — agent guidance for organizing product docs
- `docs/product/ideas/AGENTS.md`, `docs/product/shaping/AGENTS.md`, `docs/product/features/AGENTS.md` — the three stage directories, each with its agent guidance

**This workflow runs once per project.** Skip only when every scaffold file exists: `docs/product/README.md`, `docs/product/AGENTS.md`, `docs/product/ideas/AGENTS.md`, `docs/product/shaping/AGENTS.md` and `docs/product/features/AGENTS.md`. If any is missing, for example after an interrupted run, re-run `scripts/init.sh`. It never overwrites, so it fills only the gaps.

### Foundation workflow

**Trigger:** Either of two entry points:

- The user asks to create, update or approve product-anchor docs, such as the constitution or the vision.
- The agent is about to draft a PRD and the Foundation Gate has not passed: `docs/product/constitution.md` or `docs/product/vision.md` is missing, unapproved or unversioned.

A missing foundation document does not trigger this workflow during ideas, discovery, design or other shaping work. Raise it when PRD drafting is next.

**Process:** Establish product-anchor docs in this hierarchy:

1. Product Constitution workflow: create, ratify, or amend approved, versioned `docs/product/constitution.md`. Consult `references/product-constitution.md` for `grill-with-docs` dependency behavior, Constitution Grill workflow, versioning, amendment behavior, and constitution alignment checks.
2. Product Vision workflow: run the Vision Grill after Constitution approval. Consult `references/product-vision.md` for `grill-with-docs` dependency behavior, context/ADR coordination, and vision versioning.
3. Additional product-anchor workflows: planned extension point for product-anchor documents when approved.
4. Foundation Gate: complete only when approved, versioned `docs/product/constitution.md` and approved, versioned `docs/product/vision.md` exist.

**Output:** Approved, versioned `docs/product/constitution.md`; approved, versioned `docs/product/vision.md`; optional `CONTEXT-MAP.md`, `docs/product/CONTEXT.md`, and ADRs when approved and used.

**Foundation Gate:** Do not draft the first PRD until the user approves `docs/product/constitution.md`, it has version metadata, and approved, versioned `docs/product/vision.md` exists. The gate blocks PRD drafting only: ideas, discovery, design and other shaping work may proceed before it passes.

### Discovery and Design

**Trigger:** An idea, feature request, or problem statement arrives, or the maintainer moves an idea to `shaping/`.

**Process:** Run idea discovery first (`references/idea-discovery-and-spikes.md`) and bring its questions to the brainstorming session. Then invoke the `brainstorming` skill. It handles collaborative exploration, approach proposals, and design approval. When a shaping question needs a prototype, run a spike.

Override the brainstorming skill's own hand-off. It saves its design under `docs/superpowers/specs/` and then invokes `writing-plans`. Here, save the approved design as the change's shaping document in `docs/product/shaping/{feature}/`, then return control to this skill. Do not invoke `writing-plans` or plan implementation before the change is ratified.

An early idea that nobody is shaping yet goes to `docs/product/ideas/` instead, with no gate.

**Output:** Approved design, saved as the change's shaping document in `docs/product/shaping/{feature}/`.

**Gate:** Do not proceed to Requirements until the design is approved.

### Requirements

**Trigger:** Design document is approved.

**Required inputs:** Approved design document, approved, versioned `docs/product/constitution.md`, and approved, versioned `docs/product/vision.md`. Missing, unapproved, or unversioned foundation documents block first-PRD requirements work.

**Process:** Create product and technical requirements documents. Consult `references/requirements.md` for structure, conventions, constitution alignment, and vision alignment.

**Gate:** The PRD defines *what*; the TRD defines *how*. Present the PRD for human approval before writing the TRD. This prevents wasted architectural work if the requirements shift.

**Output:**
- `docs/product/shaping/{feature}/PRD.md`
- `docs/product/shaping/{feature}/TRD.md`

**Gate:** Both documents reviewed and approved before proceeding. Run configured review passes (see Configuration).

**Artifacts live at platform level** — requirements describe what the product does regardless of surface.

### User Stories

**Trigger:** PRD and TRD are reviewed and stable.

**Process:** Decompose PRD requirements into user-facing narratives. Consult `references/user-stories.md` for format, sizing guidance, and acceptance criteria conventions.

**Output:** Story files at `docs/product/shaping/{feature}/stories/`.

**Gate:** Stories reviewed and approved. Run configured review passes.

**Stories are platform-level** — they describe user intent, not surface-specific interactions.

### BDD Scenarios

**Trigger:** User stories have acceptance criteria defined.

**Process:** Express acceptance criteria as Gherkin scenarios. Consult `references/bdd-scenarios.md` for the boundary rule, file placement, and writing conventions.

**Output:**
- Platform-level scenarios: `docs/product/shaping/{feature}/scenarios/*.feature`
- Surface-specific scenarios: `apps/{surface}/docs/features/{feature}/scenarios/*.feature`, written now, before promotion

**Gate:** Scenarios reviewed and approved. Run configured review passes.

**Boundary rule:** If the Given/When/Then language is surface-neutral, the scenario is platform-level. If it references a specific interaction model (swipe, D-pad, gaze), it is surface-specific.

### Promotion

**Trigger:** Scenarios are reviewed and cover the acceptance criteria.

**Process:** Open a promotion PR that moves the change's approved documents from `docs/product/shaping/{feature}/` into `docs/product/features/{feature}/`. The maintainer reviews it. Merging the promotion PR ratifies the change; the merge is the approval record. Code alone never admits a spec, so a change whose code has already shipped still goes through promotion.

The promotion PR also lists each app-local scenario file under `apps/{surface}/docs/features/{feature}/scenarios/` that it adds or changes, so the maintainer ratifies surface-specific scenarios with the rest of the change.

The feature-root destination is provisional. It holds until the feature-evolution pathway (issue #23) gives each change its own directory. Until then, check for collisions before moving anything: if the destination already holds a PRD, TRD, story or scenario with the same name as one being promoted, stop and ask the maintainer. Never overwrite a ratified document during promotion.

**Output:** The ratified change in `docs/product/features/{feature}/`.

**Gate:** Do not plan implementation until the promotion PR has merged.

### Implementation Planning

**Trigger:** The change's promotion PR has merged.

**Process:** Run idea discovery first. Load the approved constitution and approved vision with the ratified platform scenarios from `docs/product/features/{feature}/scenarios/` and the ratified app-local scenarios under `apps/{surface}/docs/features/{feature}/scenarios/` that the merged promotion PR listed. Read each app-local scenario as it stood at that PR's merge commit (`git show <merge-sha>:<path>`), because a later change may already be editing the working copy. Then invoke the `writing-plans` skill. It creates a detailed, task-by-task implementation plan with TDD steps, file paths, and verification criteria. Stop before planning if the plan would violate `MUST NOT` language, weaken a constitutional principle, conflict with the approved vision, or exceed clear authority.

**Output:** Implementation plan at `docs/plans/YYYY-MM-DD-<topic>.md`.

## Gates and Review Passes

### Gate behavior

At each gate:
1. The agent presents artifacts to the human for review
2. If review passes are configured for this gate, they run first and findings are included in the presentation
3. The human approves, requests changes, or rejects
4. On approval, proceed to next workflow. On changes, iterate and re-present.

### Configurable review passes

Review passes are optional automated checks that run at gates before human review. They are configured per-project or per-user (see Configuration). Examples:

- **Constitution alignment check** — verify PRD satisfies all governance principles
- **Traceability audit** — verify every FR-* is covered by a story, every story by a scenario
- **Code review agent** — run a review skill (e.g., `coderabbit:review`) against the artifacts
- **Custom review prompt** — project-specific review instructions from `AGENTS.md`

If no review passes are configured for a gate, the gate is human-only.

## Configuration

Configuration lives in two locations, with project-level overriding user-level:

- **User-level:** `~/.config/prometheas-product-development-skill/`
- **Project-level:** `$PROJECT_ROOT/.config/prometheas-product-development-skill/`

### settings.toml

Declarative, structured configuration for what runs where:

```toml
[review_gates.requirements]
reviews = ["constitution-check"]

[review_gates.user_stories]
reviews = ["traceability-audit"]

[review_gates.bdd_scenarios]
reviews = ["traceability-audit", "coderabbit:review"]

[workflows]
use_subagents = true      # Delegate heavy writing to sub-agents
prd_before_trd = true     # Human approves PRD before TRD
```

### AGENTS.md

Natural language instructions that review agents receive as context. Use this for nuanced, project-specific guidance that doesn't fit structured config:

```markdown
## Review Context
When reviewing PRDs, ensure constitution alignment with particular
attention to Principle II (Privacy).

## Requirements Notes
All TRDs must follow the vendor-agnostic facade pattern.
```

### Merge behavior

Project-level `settings.toml` overrides user-level per-key. Project-level `AGENTS.md` is appended after user-level `AGENTS.md`, so project-specific instructions take precedence in context.

### No configuration

If neither config location exists, the skill runs with defaults: human-only gates, no automated review passes, sub-agents used at the agent's discretion based on context size.

## Context Management

Requirements, User Stories, and BDD Scenarios involve substantial writing. To keep the main context focused on orchestration and human collaboration, delegate heavy writing to sub-agents. The lifecycle is sequential — never run workflows in parallel.

### Sub-agent dispatch pattern

For each writing workflow, dispatch a sub-agent with only the inputs it needs:

| Workflow | Sub-agent receives | Sub-agent returns |
|----------|-------------------|-------------------|
| Requirements PRD | Shaping document, constitution, vision, `references/requirements.md`, ratified features in `features/` as examples, if any | PRD written to disk |
| Requirements TRD | Approved PRD, constitution, vision, `references/requirements.md`, ratified features in `features/` as examples, if any | TRD written to disk |
| Idea discovery | Summary of the work, `docs/product/ideas/`, report format from `references/idea-discovery-and-spikes.md` | Report of relevant ideas, nothing else |
| User Stories | Approved PRD, TRD, constitution, vision, `references/user-stories.md` | Story files written to disk |
| BDD Scenarios | User stories, TRD, constitution, vision, `references/bdd-scenarios.md` | `.feature` files written to disk |

The main context reviews sub-agent output with the human and iterates if needed.

### When to stay in main context

Not every workflow needs a sub-agent. Stay in the main context when:
- The human wants to collaborate interactively on the artifact
- The feature is small enough that writing fits comfortably in context
- The human explicitly asks to work through it together

## Documentation Hierarchy

All product documentation follows a three-tier hierarchy. See `docs/product/README.md` for the full specification.

| Tier | Location | Contains |
|------|----------|----------|
| Platform | `docs/product/` | Foundation documents and the `ideas/`, `shaping/` and `features/` stages: PRDs, TRDs, user stories, platform-level scenarios |
| App | `apps/{surface}/docs/` | Surface-specific scenarios |
| Code | `apps/{surface}/tests/` | Step definitions (test automation) |

## Workflow Selection

Not every feature starts at the beginning. Match the entry point to the current state:

| Starting point | Enter at |
|---------------|----------|
| No `docs/product/` directory, or any scaffold file missing (`README.md`, `AGENTS.md`, or a stage `AGENTS.md`) | Project Setup |
| Missing, unapproved, or unversioned constitution or vision before first PRD | Foundation workflow |
| Early idea nobody is shaping yet | Record it in `ideas/` |
| Vague idea, no clarity on approach | Discovery and Design |
| Clear requirements, needs documentation | Requirements after Foundation Gate |
| PRD exists, needs decomposition | User Stories |
| Stories exist, needs testable criteria | BDD Scenarios |
| Approved change in `shaping/`, not yet ratified | Promotion |
| Ratified change in `features/`, needs implementation | Implementation Planning |
| Code exists with no spec | Discovery and Design (code alone never admits a spec) |

Clear requirements may skip brainstorming only after Foundation Gate passes. If this is the first PRD and `docs/product/constitution.md` or `docs/product/vision.md` is missing, unapproved, or unversioned, run the Foundation workflow before Requirements.

## Skill Delegation

This skill orchestrates the lifecycle but delegates to specialized skills for bookend workflows:

- **Discovery and Design:** Delegate to `brainstorming` skill
- **Requirements, User Stories, BDD Scenarios:** Follow the reference files in this skill
- **Implementation Planning:** Delegate to `writing-plans` skill

## Specification Evolution

Product specifications are living artifacts. Different artifact types evolve at different rates. Consult `docs/METHODOLOGY.md` for the full methodology. Summary:

| Artifact | Strategy |
|----------|----------|
| Constitution, Vision | Immutable + supersede (semver) |
| Idea, shaping document | Draft; authority comes from the stage directory |
| PRD, TRD | Living document with changelog |
| User Stories | Living — add, complete, archive |
| Platform Scenarios | Living + self-verifying |
| Surface Scenarios | Living + self-verifying |

A change to requirements, stories or scenarios is drafted in `shaping/{feature}/` and ratified by a promotion PR, like a new feature. Only edits that don't change meaning (typos, links, clarifications) go directly into ratified documents. When updating an existing spec, append to its changelog with date, change, and rationale. When changes are so extensive the document is unrecognizable from its original form, supersede with a new document instead.

## Reference Files

Detailed guidance for each workflow lives in reference files to keep context targeted. Each file is named for its workflow:

- **`references/initialization.md`** — Project initialization workflow, placeholders, post-init steps
- **`references/product-constitution.md`** — Product Constitution workflow, Foundation Gate, Constitution Grill, versioning, amendment behavior, and alignment checks
- **`references/product-vision.md`** — Product Vision workflow, Foundation Gate, Vision Grill, versioning, and context/ADR coordination
- **`references/idea-discovery-and-spikes.md`** — Idea discovery before a design or plan, spikes, and the decision ledger
- **`references/requirements.md`** — PRD and TRD structure, conventions, constitution and vision checks
- **`references/user-stories.md`** — Story format, acceptance criteria, sizing
- **`references/bdd-scenarios.md`** — Gherkin conventions, boundary rule, file placement
- **`docs/METHODOLOGY.md`** — Specification evolution strategies, changelog conventions, supersession rules

Load `references/source/product-constitution-guide.md` only through `references/product-constitution.md` when exact source detail is needed. Load `references/source/vision-document-guide.md` only through `references/product-vision.md` when exact source detail is needed.

## Scripts

- **`scripts/init.sh`** — Project initialization script. Scaffolds `docs/product/` from templates with placeholder substitution. Supports interactive prompts, CLI arguments, and `--dry-run`.

## Templates

- **`templates/README.md.tmpl`** — Documentation hierarchy template
- **`templates/AGENTS.md.tmpl`** — Agent guidance template
- **`templates/ideas/AGENTS.md.tmpl`**, **`templates/shaping/AGENTS.md.tmpl`**, **`templates/features/AGENTS.md.tmpl`** — Stage guidance: each stage's authority, and when agents read it or stay out
