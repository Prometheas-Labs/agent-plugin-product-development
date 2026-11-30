---
name: product-development
description: "Use when the user asks to create a feature, write a PRD or TRD, add user stories, write scenarios, create acceptance criteria, capture an idea, shape a change, run a spike, promote a change, ratify a change, review a promotion PR, triage open questions, draft or send the implementation handoff, draft downstream comments, make a tech decision, research compliance or standards, run the pre-ship Release Check, execute a delivery-plan step (for example a rollout), record a ship signal, canonize a shipped change, hand a ratified change to implementation, map change states to a project board, modernize specs written with version 0.1.0 of this skill, retrofit a codebase that has no specs, initialize product docs, set up product documentation, create, approve, amend, or validate a Product Constitution, run the Constitution Grill, create or maintain Product Vision, run a Vision Grill, or work anywhere in the product development lifecycle from project setup through canonization."
---

# Product Development Lifecycle

Guide features through the product development lifecycle from idea to the implementation handoff, and keep each feature spec true once its changes ship. Implementation itself belongs to the implementation workflow, such as the `delivery-engineering` plugin. Each workflow produces specific artifacts that feed into the next. Workflow transitions are gated by human review, with optional automated review passes.

The skill's glossary is [CONTEXT.md](CONTEXT.md). Use its terms exactly, in conversation and in the documents you write. A word listed under _Avoid_ must not be used as a name for that entry's concept; it stays correct when it names something else, such as the PRD or an implementation plan.

## Lifecycle Map

```
[Project Setup]                              ← one-time setup (scripts/init.sh)
  ↓
Foundation workflow
  ├─ Product Constitution approval
  ├─ Product Vision workflow (Vision Grill)
  ├─ further foundation document types (planned extension point)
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
Promotion                             ← overlap check; promotion PR moves the change to features/{feature}/changes/{change}/
  ↓  [maintainer merges = ratification]
Handoff                               ← drafted at ratification; sent once no implementation-level question is open
  ↓
Implementation                        ← delivery-engineering or the project's own workflow; no plans in Git
  ↓
Release Check                         ← release-level open-questions check, before the ship signal
  ↓  [project's ship signal fires]    → Shipped entry in the feature log
Canonization                          ← coverage and base checks; deltas applied to the feature spec; change archived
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

## Feature Bundles and Changes

Each feature has a feature bundle, `docs/product/features/{feature}/`, inside the product's OKF bundle at `docs/product/`. It separates what the feature does now from the changes that got it there:

- The **feature spec**, `{feature}-spec.md` (the feature overview) plus one facet spec per user type, workflow or contract, describes shipped behavior only, in durable tense. Only canonization changes its meaning.
- A **change** is one bounded addition to or revision of the feature, including its first version. Every PRD and TRD describes a change. The change's **deltas** list the spec units it adds, modifies or removes, with base text for each modified or removed unit. The change keeps its own stories and scenarios until it is canonized.
- The **feature log**, `log.md`, records the feature's history and reasons. The **lineage log**, `features/log.md`, records feature splits, merges and drops, dropped changes, and promotion PRs closed without merging.

A change's state comes from its path plus two recorded signals: Idea, Shaping, In review (promotion PR open), Ratified (in `changes/{change}/`), Shipped (still in `changes/{change}/`, with a Shipped entry in the feature log), Canonized (in `changes/archive/`) or Dropped (deleted, with a lineage-log entry).

Consult `references/feature-bundles.md` for the bundle layout, spec units, the OKF `status` mapping and both logs, and `references/changes-and-deltas.md` for the change and delta contract, the overlap and base checks, and worked examples. Consult `references/okf-profile.md` for the front matter every product document carries, the closed `type` list, the generated indexes and the profile checks; regenerate the indexes from the project root with `python3 "<skill-dir>/scripts/okf-profile.py" index docs/product` whenever a document is added, moved or retitled, where `<skill-dir>` is this skill's installed directory. While feature folders written with 0.1.0 await modernization, every index and check command runs with one `--pending` for each of them (`references/open-questions.md#while-modernization-is-in-progress`).

When the project tracks changes on a board, such as GitHub Projects, consult `references/board-mapping.md`: one item per change, a "Spec state" field, moves on repository events, and the repository wins over the board. Every board write needs the maintainer's approval.

## Workflows

### Project Setup

**Trigger:** The project does not yet have a `docs/product/` directory or is missing one of the scaffold files or the bundle root, `docs/product/index.md`, listed under Output, or the user asks to "initialize product docs" or "set up product documentation."

**Process:** Run the initialization script (`"<skill-dir>/scripts/init.sh" <project-root>`) to scaffold the documentation structure, including the three stage directories. The script uses templates with placeholders, auto-detects project context (name, surfaces), and prompts the user for domain-specific values. Then generate the OKF indexes from the project root, `python3 "<skill-dir>/scripts/okf-profile.py" index docs/product`, which writes the bundle root, `docs/product/index.md`; the script prints this step, since it needs PyYAML. Consult `references/initialization.md` for the full workflow.

**Output:**
- `docs/product/README.md` — documentation hierarchy and boundary rules
- `docs/product/AGENTS.md` — agent guidance for organizing product docs
- `docs/product/ideas/AGENTS.md`, `docs/product/shaping/AGENTS.md`, `docs/product/features/AGENTS.md` — the three stage directories, each with its agent guidance
- `docs/product/open-questions.md` — the register of product-wide open questions and the generated open-questions index
- `docs/product/index.md` — the OKF bundle root, with an `index.md` in every directory, generated by `okf-profile.py`

**This workflow runs once per project.** Skip only when every scaffold file exists, `docs/product/README.md`, `docs/product/AGENTS.md`, `docs/product/ideas/AGENTS.md`, `docs/product/shaping/AGENTS.md`, `docs/product/features/AGENTS.md` and `docs/product/open-questions.md`, and so does the bundle root, `docs/product/index.md`. If a scaffold file is missing, for example after an interrupted run, re-run `"<skill-dir>/scripts/init.sh" .` from the project root. It never overwrites, so it fills only the gaps. If only `docs/product/index.md` is missing, Setup stopped before index generation, for example because `python3` lacks PyYAML and `okf-profile.py` exited 2: resume there with a `python3` that has PyYAML (`references/initialization.md#post-initialization`).

### Foundation workflow

**Trigger:** Either of two entry points:

- The user asks to create, update or approve foundation documents: the constitution or the vision.
- The agent is about to draft a PRD and the Foundation Gate has not passed: `docs/product/constitution.md` or `docs/product/vision.md` is missing, unapproved or unversioned.

A missing foundation document does not trigger this workflow during ideas, discovery, design or other shaping work. Raise it when PRD drafting is next.

**Process:** Establish the foundation documents in this order:

1. Product Constitution workflow: create, ratify, or amend approved, versioned `docs/product/constitution.md`. Consult `references/product-constitution.md` for `grill-with-docs` dependency behavior, Constitution Grill workflow, versioning, amendment behavior, and constitution alignment checks.
2. Product Vision workflow: run the Vision Grill after Constitution approval. The vision is a six-part core; material that changes more often goes in companion documents linked from it, the delivery plan (`roadmap.md`), research notes (`research/`) and the open-questions register. Consult `references/product-vision.md` for `grill-with-docs` dependency behavior, the core and its companions, the Decided label, splitting an existing vision, context/ADR coordination, and vision versioning.
3. Further foundation document types: a planned extension point. The foundation documents are the constitution and the vision; another document type joins them only when the maintainer approves it, with its own workflow.
4. Foundation Gate: complete only when approved, versioned `docs/product/constitution.md` and approved, versioned `docs/product/vision.md` exist.

**Output:** Approved, versioned `docs/product/constitution.md`; approved, versioned `docs/product/vision.md`; optional `CONTEXT-MAP.md`, `docs/product/CONTEXT.md`, and ADRs when approved and used.

**Foundation Gate:** Do not draft the first PRD until the user approves `docs/product/constitution.md`, it has version metadata, and approved, versioned `docs/product/vision.md` exists. The gate blocks PRD drafting only: ideas, discovery, design and other shaping work may proceed before it passes.

### Discovery and Design

**Trigger:** An idea, feature request, or problem statement arrives, or the maintainer moves an idea to `shaping/`.

**Process:** Run idea discovery first (`references/idea-discovery-and-spikes.md`) and bring its questions to the brainstorming session. Classify the work as a new feature, an incremental amendment, an evolution or migration, or a fundamental change (`references/changes-and-deltas.md`); work on an existing feature is a change to that feature, never a competing feature directory. Then invoke the `brainstorming` skill. It handles collaborative exploration, approach proposals, and design approval. When a shaping question needs a prototype, run a spike.

Override the brainstorming skill's own hand-off. It saves its design under `docs/superpowers/specs/` and then invokes `writing-plans`. Here, save the approved design as the change's shaping document in `docs/product/shaping/{feature}--{change}/`, then return control to this skill. The shaping document includes the change's provenance record (`references/changes-and-deltas.md`, Provenance). A change to an existing feature names it in the shaping document's front matter: `x-amends: {feature}`. The override ends there: this skill never invokes `writing-plans` or plans implementation, which belongs to the implementation workflow.

When the requirements are already clear and the Foundation Gate has passed, skip brainstorming: write them as the change's shaping document, provenance record included, and get the maintainer's approval of it as the design.

An early idea that nobody is shaping yet goes to `docs/product/ideas/` instead, with no gate.

**Output:** Approved design, saved as the change's shaping document in `docs/product/shaping/{feature}--{change}/`.

**Gate:** Do not proceed to Requirements until the design is approved.

### Requirements

**Trigger:** Design document is approved.

**Required inputs:** Approved design document, approved, versioned `docs/product/constitution.md`, and approved, versioned `docs/product/vision.md`. Missing, unapproved, or unversioned foundation documents block first-PRD requirements work.

**Process:** Create the change's product and technical requirements documents and its deltas. The PRD and TRD describe this change, even when it is the feature's first version; for a feature that already exists, read its feature spec first. Consult `references/requirements.md` for structure, conventions, constitution alignment, and vision alignment, and `references/changes-and-deltas.md` for the delta format.

**Gate:** The PRD defines *what*; the TRD defines *how*. Present the PRD for human approval before writing the TRD. This prevents wasted architectural work if the requirements shift.

**Output:**
- `docs/product/shaping/{feature}--{change}/PRD.md`
- `docs/product/shaping/{feature}--{change}/TRD.md`
- `docs/product/shaping/{feature}--{change}/deltas/{facet}.delta.md`, one per feature spec document the change touches

**Gate:** Both documents reviewed and approved before proceeding. Run configured review passes (see Configuration).

**Artifacts live at platform level** — requirements describe what the product does regardless of surface.

### User Stories

**Trigger:** PRD and TRD are reviewed and stable.

**Process:** Decompose PRD requirements into user-facing narratives. Consult `references/user-stories.md` for format, sizing guidance, and acceptance criteria conventions.

**Output:** Story files at `docs/product/shaping/{feature}--{change}/stories/`. A revised story is listed in the change's deltas as a whole-file unit.

**Gate:** Stories reviewed and approved. Run configured review passes.

**Stories are platform-level** — they describe user intent, not surface-specific interactions.

### BDD Scenarios

**Trigger:** User stories have acceptance criteria defined.

**Process:** Express acceptance criteria as Gherkin scenarios. Consult `references/bdd-scenarios.md` for the boundary rule, file placement, and writing conventions.

**Output:**
- Platform-level scenarios: `docs/product/shaping/{feature}--{change}/scenarios/*.feature`, each revised scenario file listed in the change's deltas as a whole-file unit
- Surface-specific scenarios: `apps/{surface}/docs/features/{feature}/scenarios/*.feature`, written now, before promotion

**Gate:** Scenarios reviewed and approved. Run configured review passes.

**Boundary rule:** If the Given/When/Then language is surface-neutral, the scenario is platform-level. If it references a specific interaction model (swipe, D-pad, gaze), it is surface-specific.

### Promotion

**Trigger:** Scenarios are reviewed and cover the acceptance criteria.

**Process:** Follow `references/ratification.md` for the ratification checks and the promotion PR body, and review the PR against the checklist in `references/promotion-review.md`, which the `spec-reviewer` agent uses. Run the overlap check (`references/changes-and-deltas.md`) and put its report in the promotion PR. Before the promotion PR opens, the approved change must be on the default branch in `docs/product/shaping/{feature}--{change}/`: if its approved documents are not there yet, land them first, in a PR of its own, opened with the maintainer's approval. The promotion PR then shows the move from `shaping/` to `features/` that board mapping detects, and closing it without merging leaves the change in `shaping/` (`references/board-mapping.md`). With the maintainer's approval, open a promotion PR that moves the change's approved documents from `docs/product/shaping/{feature}--{change}/` into `docs/product/features/{feature}/changes/{change}/`, sets their OKF `status` to `stable`, and adds a Ratified entry to the feature log. For a new feature, the PR also creates the feature bundle: a metadata-only feature overview that claims no behavior, `log.md` and `changes/`. The first canonization writes the complete overview and the facet specs (`references/feature-bundles.md`). The maintainer reviews it and orders or combines any overlapping changes. Run the overlap check again just before the PR merges. At both points, also run the design-level open-questions check (`references/open-questions.md`): no open `design` or `none yet` question may name the change unless the maintainer approved its deferral. Merging the promotion PR ratifies the change; the merge is the approval record. Code alone never admits a spec, so a change whose code has already shipped still goes through promotion.

The promotion PR also lists each app-local scenario file under `apps/{surface}/docs/features/{feature}/scenarios/` that it adds or changes, so the maintainer ratifies surface-specific scenarios with the rest of the change.

Check for collisions before moving anything: if the change is named `archive` (reserved for the change archive), `features/{feature}/changes/{change}/` already exists, the change name is already used in the change archive, or a new feature's bundle already exists, stop and ask the maintainer. Never overwrite a ratified document during promotion.

**Output:** The ratified change in `docs/product/features/{feature}/changes/{change}/`.

**Gate:** Do not start implementation until the promotion PR has merged.

### Handoff

**Trigger:** The change's promotion PR has merged.

**Process:** Draft the handoff from the promotion PR's merge commit: the ratified change (its PRD, TRD and every delta, feature-qualified ones included), its stories and scenarios, every document a delta targets, the foundation documents, the project's ship signal and any open release-level questions. For a feature's first change, the change's deltas describe the spec to be. The ratified documents stay pinned to the merge commit; answers the maintainer approves later are linked at the commits that recorded them, and the release-level questions are listed as of the commit the handoff is sent from. Send it once no implementation-level question remains open: `python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product {feature}/{change} --level implementation` exits 0, run with `--pending` while feature folders written with 0.1.0 await modernization. If it lists questions, triage them with the maintainer (`references/open-question-triage.md`) and run it again. Filing the handoff as the implementation issue waits for the maintainer's approval. Consult `references/implementation-handoff.md` for its contents, the send condition and an example. The skill drafts the handoff and stops there; the implementation workflow, such as the `delivery-engineering` plugin, takes it from there.

**Output:** The handoff, sent to the implementation workflow.

**Gate:** Do not start implementation until the handoff has been sent.

### Implementation

**Trigger:** The handoff has been sent.

**Process:** The skill does not plan or run implementation. The implementation workflow takes the sent handoff: the `delivery-engineering` plugin's review-gated implementation loop, or the project's own workflow. The handoff carries everything that workflow needs from this skill (`references/implementation-handoff.md`), and it passed the implementation-level open-questions check when it was sent. Before implementation starts, run idea discovery and give its report to the implementation workflow.

Execution plans stay out of Git. `delivery-engineering` uses the PR body as the plan. Change-scoped design stays in the change's TRD, and ship order stays in the product's delivery plan (`roadmap.md`). Implementation findings stay with the implementation workflow; a product question it raises goes to the open-questions register (`references/open-questions.md`).

If implementation would violate `MUST NOT` language, weaken a constitutional principle, conflict with the approved vision, or exceed clear authority, stop and raise it with the maintainer: a change of meaning is a revision of the ratified change (`references/changes-and-deltas.md`, Changing a ratified change).

**Output:** None in this skill. The implementation workflow's output is the work that the ship signal makes live.

### Release Check

**Trigger:** Someone is about to fire the ship signal for a ratified change (merge the implementation PR, cut the release, or widen the feature flag to everyone, whichever the project names), or to execute a step in the delivery plan.

**Process:** Whoever will fire the ship signal runs the release-level open-questions check (`references/open-questions.md`), `python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product {feature}/{change} --level release`: no open `design`, `implementation`, `release` or `none yet` question may name the change unless its deferral is approved. When merging the implementation PR is the ship signal, the implementation workflow runs this check before that merge. While feature folders written with 0.1.0 await modernization, the check runs with `--pending` and the maintainer triages their questions too (`references/open-questions.md#while-modernization-is-in-progress`).

Release questions can also name a delivery-plan step, by path and anchor. Before executing a delivery-plan step, run the same check, with the same `--pending`, on the step: `python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product roadmap.md#broader-rollout --level release`. The step's check also lists the questions that block the whole delivery plan, scoped to `this document` in `roadmap.md`. When that step fires a change's ship signal, run both checks, the change's and the step's.

**Gate:** Do not fire the ship signal until its checks pass, and do not execute a delivery-plan step until its check passes.

### Ship Signal and Canonization

**Trigger:** The project's ship signal fires for a ratified change: the event the project names as making a change live, such as the implementation PR merging, a release, or a feature flag reaching everyone.

**Process:** Record a Shipped entry in the feature log with the signal and its evidence, and land it on the default branch before canonization starts; the change stays in `docs/product/features/{feature}/changes/{change}/` and is now Shipped. If the feature log already has a Shipped entry for the change, reuse it. Then canonize it, following `references/canonization.md`:

1. **Coverage check:** account for each requirement and scenario as shipped, changed or deferred. A change in meaning needs the maintainer's approval; each deferred item becomes a shaping item. Reconcile the deltas with the accounting; the ratified deltas stay as they were.
2. **Base check:** rebase any delta whose base text has drifted, with the maintainer's confirmation of any change in meaning.
3. **Apply** the reconciled deltas, and move the story and scenario files they list to the feature root.
4. **Archive** the change to `changes/archive/YYYY-MM-DD-{change}/`. It is now Canonized.
5. **Log** a Canonized entry in the feature log.

`references/changes-and-deltas.md` defines the delta contract the workflow consumes.

**Output:** The Shipped entry on the default branch, then the canonization PR: the updated feature spec, stories and scenarios at the feature root; the archived change; shaping items for deferred work; the Canonized feature-log entry.

**Gate:** Opening the canonization PR waits for the maintainer's approval. The maintainer confirms any change in meaning, any deferred item and any rebased delta before it merges. Run the base check again just before it merges.

## Modernization

**Trigger:** The project has specs written with version 0.1.0 of this skill: a feature folder with one PRD and one TRD edited in place, changelog tables, status fields, or committed implementation plans.

**Process:** Follow `references/modernization.md`, one feature folder at a time, in one modernization PR each: archive the original PRD and TRD byte for byte, derive the feature spec from what shipped, have the maintainer rule on each mismatch, carry unbuilt requirements forward as a change in `shaping/`, convert the history, move plans out, and retire artifacts with the maintainer's approval.

**Gate:** Opening the modernization PR waits for the maintainer's approval. The maintainer rules on every mismatch and approves every retirement before it merges. Work carried forward is not ratified: it needs its own promotion PR.

## Retrofit

**Trigger:** The project has features in code but no product docs for them, or specs only in other formats, such as Spec Kit, OpenSpec, or design and plan files from other agent workflows.

**Process:** Follow `references/retrofit.md`: interview the maintainer in a braindump run like the Vision Grill, run the eight feature lenses, each in its own subagent, reconcile their reports into one feature inventory, and route each approved feature to modernization, `shaping/` or `ideas/`. When at least two of the guide's large-codebase thresholds hold, explain why and recommend that the user invoke `wayfinder`; the agent never invokes it, each GitHub write it makes still waits for the maintainer's approval (GitHub Writes), and the retrofit works without it.

**Gate:** The maintainer approves the feature inventory before anything is seeded. The approval sets the scope of the retrofit only and ratifies nothing: no feature reaches `features/` without a promotion PR. Opening the retrofit PR waits for the maintainer's approval, and the inventory is deleted once its features are seeded.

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
- **Promotion review** — review the promotion PR against `references/promotion-review.md`, with the `spec-reviewer` agent where the harness has one
- **Traceability audit** — verify every FR-* is covered by a story, every story by a scenario
- **Code review agent** — run a review skill (e.g., `coderabbit:review`) against the artifacts
- **Custom review prompt** — project-specific review instructions from `AGENTS.md`

If no review passes are configured for a gate, the gate is human-only.

## Supporting Workflows

These workflows run inside the lifecycle when their trigger arises. None of them moves a change to another stage.

- **Open-question triage** (`references/open-question-triage.md`): a check lists open questions that hold a change, or the maintainer asks to triage. Works one question at a time and classifies each by blocking level.
- **Downstream comments** (`references/downstream-comments.md`): a decision affects work someone else owns later. The skill drafts the comments; posting waits for the maintainer's approval.
- **Tech decisions** (`references/tech-decisions.md`): a TRD needs a technology choice. The decision lands in the change's TRD, with an ADR when it is consequential.
- **Compliance research** (`references/compliance-research.md`): a requirement or decision depends on a law, regulation, standard or platform policy. Claims that land in a spec, TRD or ADR cite primary sources there.
- **Feature tags** (`references/feature-tags.md`): code is written or reviewed for a ratified change, a feature is renamed, split, merged or dropped, or a project sets up the check. Code names its feature in an `@feature <feature-id>` tag or by a `features/<feature-id>/` path; `python3 "<skill-dir>/scripts/feature-tags.py" check` fails on any tag or path that names a missing feature.

## GitHub Writes

The skill drafts; the maintainer approves. Every write to GitHub waits for the maintainer's approval: opening a promotion PR, filing the implementation issue, posting downstream comments, moving board cards, and any other issue, PR or comment. Show the exact content first. An approval covers the writes it names and no others. The rule holds whichever workflow does the write, this skill or a GitHub helper workflow. The maintainer merges promotion PRs; an agent never does.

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
| Requirements PRD | Shaping document, constitution, vision, `references/requirements.md`, the feature spec of the feature it amends, if any | PRD written to disk |
| Requirements TRD | Approved PRD, constitution, vision, `references/requirements.md`, the feature spec of the feature it amends, if any | TRD written to disk |
| Deltas | Approved PRD and TRD, the feature spec, `references/changes-and-deltas.md` | Delta files written to disk |
| Promotion review | The promotion PR's diff, `references/promotion-review.md`, `CONTEXT.md` | Findings with severity labels and citations |
| Tech decision or compliance research | The decision or research charter, `references/tech-decisions.md` or `references/compliance-research.md` | Findings with primary sources |
| Idea discovery | Summary of the work, `docs/product/ideas/`, report format from `references/idea-discovery-and-spikes.md` | Report of relevant ideas, nothing else |
| Feature lens | Braindump summary, the scope to read, the shared preamble, its lens template and the report format from `references/retrofit.md` | Candidate features with evidence, nothing else |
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

Not every feature starts at the beginning. Match the entry point to the current state. Route by the gates already passed: a workflow starts only when its inputs are approved, and an unfinished artifact goes back to the workflow that produces it.

| Starting point | Enter at |
|---------------|----------|
| No `docs/product/` directory, any scaffold file missing (`README.md`, `AGENTS.md`, a stage `AGENTS.md`, or `open-questions.md`), or no bundle root (`docs/product/index.md`) | Project Setup; with only the bundle root missing, resume at index generation |
| Missing, unapproved, or unversioned constitution or vision before first PRD | Foundation workflow |
| Early idea nobody is shaping yet | Record it in `ideas/` |
| Vague idea, no clarity on approach | Discovery and Design |
| Clear requirements, needs documentation | Discovery and Design: record them as the change's shaping document and get it approved, skipping brainstorming once the Foundation Gate passes; then Requirements |
| PRD or TRD drafted, not yet approved | Requirements: finish its review and approval |
| PRD and TRD approved, no stories yet | User Stories |
| Stories drafted, not yet approved, or without acceptance criteria | User Stories: finish them |
| Stories approved, with acceptance criteria defined, no scenarios yet | BDD Scenarios |
| Scenarios drafted, not yet approved | BDD Scenarios: finish their review and approval |
| Discovery suggests the work may evolve an existing feature | Discovery and Design: classify the work first |
| Approved change in `shaping/` (PRD, TRD, stories and scenarios all approved), not yet ratified | Promotion |
| Ratified change in `features/{feature}/changes/`, handoff not sent | Handoff |
| Handoff sent, needs implementation | Implementation |
| A check lists open questions that hold a change | Open-question triage |
| A TRD needs a technology choice | Tech decisions |
| A requirement depends on a law, regulation or standard | Compliance research |
| About to fire the ship signal for a ratified change | Release Check |
| About to execute a step in the delivery plan | Release Check |
| Ship signal fired for a ratified change | Ship Signal and Canonization |
| Shipped change waiting for canonization | Ship Signal and Canonization |
| One behavior exists in code with no spec | Discovery and Design (code alone never admits a spec) |
| A codebase whose features have no product docs, or specs only in other formats (Spec Kit, OpenSpec, design and plan files) | Retrofit (`references/retrofit.md`) |
| Specs written with version 0.1.0 of this skill (a PRD and TRD per feature folder, changelog tables, committed plans) | Modernization (`references/modernization.md`) |

Clear requirements may skip brainstorming only after the Foundation Gate passes, never the approved shaping document: Requirements starts from an approved design (`references/requirements.md`), so record them as the change's shaping document and get it approved first. If this is the first PRD and `docs/product/constitution.md` or `docs/product/vision.md` is missing, unapproved, or unversioned, run the Foundation workflow before Requirements.

## Skill Delegation

This skill orchestrates the lifecycle but delegates the bookend workflows:

- **Discovery and Design:** Delegate to `brainstorming` skill
- **Requirements, User Stories, BDD Scenarios:** Follow the reference files in this skill
- **Implementation:** Hand off to `delivery-engineering` or the project's own workflow; this skill writes no implementation plan

## Specification Evolution

Product specifications are living artifacts, and each kind changes in its own way. Consult `docs/METHODOLOGY.md` for the full methodology. Summary:

| Artifact | Strategy |
|----------|----------|
| Constitution, Vision | Immutable + supersede (semver) |
| Vision companion documents | Current state; each change approved by the maintainer, consistent with the core |
| Research notes | Dated; superseded by a newer note, never edited in place |
| Idea, shaping document | Draft; authority comes from the stage directory |
| Change: PRD, TRD, deltas, its stories and scenarios | Dated record of one change; archived at canonization |
| Feature spec, feature-root stories and scenarios | Current state; changed only by canonization |
| Platform and surface scenarios | Self-verifying |
| Feature log, lineage log | Append-only history |

A change to requirements, stories or scenarios is drafted in `shaping/{feature}--{change}/` and ratified by a promotion PR, like a new feature. Only edits that don't change meaning (typos, links, clarifications) go directly into ratified documents. Change events and their reasons go in the feature log, never in spec prose. A fundamental change replaces most of a feature's spec units through its deltas, or is a lineage event recorded in the lineage log.

## Reference Files

Detailed guidance for each workflow lives in reference files to keep context targeted. Each file is named for its workflow:

- **`references/initialization.md`** — Project initialization workflow, placeholders, post-init steps
- **`references/product-constitution.md`** — Product Constitution workflow, Foundation Gate, Constitution Grill, versioning, amendment behavior, and alignment checks
- **`references/product-vision.md`** — Product Vision workflow, Foundation Gate, Vision Grill, the core vision and its companion documents, the Decided label, market-context research notes, splitting an existing vision, versioning, and context/ADR coordination
- **`references/idea-discovery-and-spikes.md`** — Idea discovery before a design or plan, spikes, and the decision ledger
- **`references/feature-bundles.md`** — Feature bundle layout, feature spec and spec units, OKF `status` mapping, feature log and lineage log
- **`references/changes-and-deltas.md`** — The change and delta contract, change states, overlap and base checks, worked examples
- **`references/board-mapping.md`** — Mapping change states to a project board: where each state comes from, the closed-PR and repository-wins rules, one item per change, spec states only
- **`references/board-mapping-github-projects.md`** — GitHub Projects setup, built-in workflows to keep off Spec state, event moves, drift correction with `gh`, walkthrough
- **`references/okf-profile.md`** — The OKF v0.3 profile of `docs/product/`: front matter, closed types and open tags, status by path, generated indexes, profile checks and the upstream validator
- **`references/requirements.md`** — PRD and TRD structure, conventions, constitution and vision checks
- **`references/open-questions.md`** — Open questions: blocking levels and their check points, resolution methods, IDs and anchors, deferral, homes and the generated index
- **`references/ratification.md`** — Ratification checks: preparing the promotion PR, the checks again before the merge, and what follows it
- **`references/promotion-review.md`** — The promotion-review checklist the `spec-reviewer` agent uses
- **`references/open-question-triage.md`** — Working through open questions one at a time by blocking level, with recorded deferrals
- **`references/implementation-handoff.md`** — The handoff: its contents, when it is drafted and sent, and an example for a feature's first change
- **`references/feature-tags.md`** — Feature tags: `@feature` comments in code, the feature path convention for files that can't carry comments, the check and its CI setup
- **`references/canonization.md`** — Recording the ship signal, the five canonization steps, the canonization PR, and a worked example with a change in meaning, a deferral and a rebased delta
- **`references/modernization.md`** — Converting a feature folder written with 0.1.0 into a feature bundle: the seven steps, archived originals, mismatch rulings, retirements, and a worked example
- **`references/retrofit.md`** — Taking a codebase without specs to features in the right stages: the maintainer braindump, the eight feature lenses with their prompt templates, the feature inventory, routing, the `wayfinder` rule for large codebases, and a worked example
- **`references/downstream-comments.md`** — Drafting comments for downstream owners; posting waits for the maintainer's approval
- **`references/tech-decisions.md`** — Technology choices for a change's TRD, with an ADR when consequential
- **`references/compliance-research.md`** — Source-cited research on laws, regulations and standards, without overclaims
- **`references/user-stories.md`** — Story format, acceptance criteria, sizing
- **`references/bdd-scenarios.md`** — Gherkin conventions, boundary rule, file placement
- **`docs/METHODOLOGY.md`** — Specification evolution strategies, the change model, feature log conventions

Load `references/source/product-constitution-guide.md` only through `references/product-constitution.md` when exact source detail is needed. Load `references/source/vision-document-guide.md` only through `references/product-vision.md` when exact source detail is needed.

## Scripts

The scripts ship with the installed skill; `scripts/init.sh` does not copy them into the project. Run each one from the project root by its installed path, such as `python3 "<skill-dir>/scripts/open-questions.py" check docs/product`, where `<skill-dir>` is the directory that holds this skill's `SKILL.md`, wherever the plugin is installed. Bundle paths such as `docs/product` resolve from the project root.

- **`scripts/init.sh`** — Project initialization script. Scaffolds `docs/product/` from templates with placeholder substitution. Supports interactive prompts, CLI arguments, and `--dry-run`.
- **`scripts/open-questions.py`** — Generates the open-questions index in `docs/product/open-questions.md`, checks it in CI, and lists the open questions that hold a change at a check point. `--pending` names each feature folder still in the 0.1.0 layout while it awaits modernization, as the profile check does: the rows of tables still in the 0.1.0 format are skipped, and valid rows there still count. See `references/open-questions.md`.
- **`scripts/feature-tags.py`** — Checks that every `@feature` tag and feature path segment in code names a feature in `docs/product/features/`. See `references/feature-tags.md`.
- **`scripts/okf-profile.py`** — OKF profile tooling. `index` regenerates every `index.md` in `docs/product/`, keeping the root front matter; `index --check` reports stale indexes; `check` runs the profile checks, skipping the originals that modernization archives without front matter; `--pending` makes `index` and `check` skip each feature folder still in the 0.1.0 layout while it awaits modernization, and check everything else. Needs PyYAML.

## Templates

- **`templates/README.md.tmpl`** — Documentation hierarchy template
- **`templates/AGENTS.md.tmpl`** — Agent guidance template
- **`templates/ideas/AGENTS.md.tmpl`**, **`templates/shaping/AGENTS.md.tmpl`**, **`templates/features/AGENTS.md.tmpl`** — Stage guidance: each stage's authority, and when agents read it or stay out
- **`templates/open-questions.md.tmpl`** — The product-wide open-questions register with its index markers
- **`templates/documents/`** — Document templates the agent copies: feature spec overview and facet, delta, feature log and lineage log, and the core vision (`vision.md.tmpl`)
