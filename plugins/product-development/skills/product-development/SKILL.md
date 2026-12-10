---
name: product-development
description: "Use when the user asks to create a feature, write a PRD or TRD, add user stories, write scenarios, create acceptance criteria, capture an idea, shape a change, run a spike, promote a change, ratify a change, review a promotion PR, triage open questions, draft or send the implementation handoff, draft downstream comments, make a tech decision, research compliance or standards, run the pre-ship Release Check, execute a delivery-plan step (for example a rollout), record a ship signal, canonize a shipped change, hand a ratified change to implementation, map change states to a project board, modernize specs written with version 0.1.0 of this skill, retrofit a codebase that has no specs, initialize product docs, set up product documentation, create, approve, amend, or validate a Product Constitution, run the Constitution Grill, create or maintain Product Vision, run a Vision Grill, or work anywhere in the product development lifecycle from project setup through canonization."
---

# Product Development Lifecycle

Guide features through the product development lifecycle from idea to the implementation handoff, and keep each feature spec true once its changes ship. Implementation itself belongs to the implementation workflow, such as the `delivery-engineering` plugin. Each workflow produces the artifacts the next one needs, and human review gates each transition.

The skill's glossary is [CONTEXT.md](CONTEXT.md). Use its terms exactly, in conversation and in the documents you write. A word listed under _Avoid_ must not be used as a name for that entry's concept; it stays correct when it names something else, such as the PRD or an implementation plan.

## Stages

A stage is a category of authority for product documents, shown by the directory a document sits in. Read a document's authority from its path, never from a status field.

| Stage | Holds | Agents treat it as |
|-------|-------|--------------------|
| `docs/product/ideas/` | Early sketches nobody is shaping yet | No requirements authority. Read an idea only when the task names it, or through idea discovery. |
| `docs/product/shaping/` | Changes being worked out: shaping documents and draft PRDs, TRDs, stories and scenarios | Tentative context for work on that feature. ADRs and contracts that a shaping document links keep their own authority. |
| `docs/product/features/` | Ratified changes and shipped feature specs | Requirements |

- The maintainer moves an idea to `shaping/` when they start shaping it.
- A PRD is drafted in `shaping/`. Merging the change's promotion PR ratifies the change and moves it into `features/`.
- Code alone never admits a spec to `features/`. Behavior that exists only in code enters through `shaping/` or `ideas/`.
- Each stage directory has an `AGENTS.md` that says when agents read it and when they stay out.
- A change to requirements, stories or scenarios is drafted in `shaping/{feature}--{change}/` and ratified by a promotion PR, like a new feature. Only edits that don't change meaning (typos, links, clarifications) go directly into ratified documents. Change events and their reasons go in the feature log, never in spec prose.

## Feature Bundles and Changes

Each feature has a feature bundle, `docs/product/features/{feature}/`, inside the product's OKF bundle at `docs/product/`. The **feature spec** describes shipped behavior only, and only canonization changes its meaning. A **change** is one bounded addition to or revision of the feature, including its first version; every PRD and TRD describes a change, and its **deltas** list the spec units it adds, modifies or removes. The **feature log**, `log.md`, records the feature's history and reasons; the **lineage log**, `features/log.md`, records feature splits, merges and drops, dropped changes, and promotion PRs closed without merging. A change's state comes from its path plus two recorded signals: Idea, Shaping, In review (promotion PR open), Ratified (in `changes/{change}/`), Shipped (still there, with a Shipped entry in the feature log), Canonized (in `changes/archive/`) or Dropped. Details: [feature-bundles.md](references/feature-bundles.md), [changes-and-deltas.md](references/changes-and-deltas.md), [okf-profile.md](references/okf-profile.md) for front matter and indexes, and `docs/METHODOLOGY.md` for how each kind of artifact evolves.

## Foundation Gate

Foundation Gate: approved, versioned constitution + approved, versioned vision before first PRD. The Foundation Gate blocks drafting a PRD, not ideas or shaping: ideas, discovery, design and other shaping work may proceed before it passes. The default order still establishes the foundation documents first, the constitution before the vision, and every later PRD checks constitution and vision alignment.

## Approvals

At each gate the agent presents the artifacts to the human, with the findings of any review passes configured for that gate, which run first. The human approves, requests changes or rejects; on changes, iterate and present again. A gate with no review passes configured is human-only. Configuring review passes: [review-configuration.md](references/review-configuration.md).

Human approval order: the design, then the PRD before the TRD is written, then the PRD and TRD with their deltas, then the stories, then the scenarios. The maintainer then ratifies by merging the promotion PR, and implementation waits for the sent handoff.

## GitHub Writes

The skill drafts; the maintainer approves. Every write to GitHub waits for the maintainer's approval: opening a promotion PR, filing the implementation issue, posting downstream comments, moving board cards, and any other issue, PR or comment. Show the exact content first. An approval covers the writes it names and no others. The rule holds whichever workflow does the write, this skill or a GitHub helper workflow. The maintainer merges promotion PRs; an agent never does.

When the project tracks changes on a board, board moves follow repository events: one item per change, a "Spec state" field, and the repository wins over the board. Every board write needs the maintainer's approval ([board-mapping.md](references/board-mapping.md), [GitHub Projects](references/board-mapping-github-projects.md)).

## Route

Route by the gates already passed. A workflow starts only when its inputs are approved, and an unfinished artifact goes back to the workflow that produces it. The lifecycle is sequential: never run its workflows in parallel. On entry, load the reference in the row's last column; it holds the procedure.

| Workflow | Enter when | Gate, and the evidence it checks | Procedure |
|----------|------------|----------------------------------|-----------|
| Project Setup | No `docs/product/` directory, any scaffold file missing (`README.md`, `AGENTS.md`, a stage `AGENTS.md`, or `open-questions.md`), or no bundle root (`docs/product/index.md`); or the user asks to initialize or set up product docs. Runs once per project. | Skip only when every scaffold file exists and so does the bundle root, `docs/product/index.md`. Run `"<skill-dir>/scripts/init.sh" <project-root>`, which never overwrites, then `python3 "<skill-dir>/scripts/okf-profile.py" index docs/product`. If only `docs/product/index.md` is missing, Setup stopped before index generation: resume there with a `python3` that has PyYAML ([post-initialization](references/initialization.md#post-initialization)). | [initialization.md](references/initialization.md) |
| Foundation workflow | Missing, unapproved, or unversioned constitution or vision before first PRD, raised when PRD drafting is next. The user asks to create, update or approve foundation documents: the constitution or the vision. A missing foundation document does not trigger this workflow during ideas, discovery, design or other shaping work. | The Foundation Gate: the user approves `docs/product/constitution.md` with version metadata (Constitution Grill), then approved, versioned `docs/product/vision.md` (Vision Grill). Further foundation document types join only with the maintainer's approval, each with its own workflow. | [product-constitution.md](references/product-constitution.md), [product-vision.md](references/product-vision.md) |
| Ideas | An early idea nobody is shaping yet. | None: record it in `docs/product/ideas/`. | [idea-discovery-and-spikes.md](references/idea-discovery-and-spikes.md) |
| Discovery and Design | An idea, feature request or problem statement arrives, the maintainer moves an idea to `shaping/`, discovery suggests the work may evolve an existing feature, one behavior exists in code with no spec, or clear requirements need documentation. | The design is approved before Requirements: the change's shaping document in `docs/product/shaping/{feature}--{change}/`, with its provenance record. | [idea-discovery-and-spikes.md](references/idea-discovery-and-spikes.md), [changes-and-deltas.md](references/changes-and-deltas.md#classifying-the-work) |
| Requirements | The design is approved; or a PRD or TRD is drafted, not yet approved: finish its review and approval. Needs the Foundation Gate. | The PRD is approved before the TRD is written, and both, with the deltas, before stories. Evidence: constitution and vision alignment; for an existing feature, its feature spec read first; one delta per feature spec document the change touches, `docs/product/shaping/{feature}--{change}/deltas/{facet}.delta.md`. | [requirements.md](references/requirements.md) |
| User Stories | PRD and TRD approved, no stories yet; or stories drafted, not yet approved, or without acceptance criteria: finish them. | Stories approved, each with acceptance criteria. Evidence: every PRD requirement covered; every story file the change adds or revises has its own whole-file delta entry, `ADDED` for a file new to the feature root, `MODIFIED` for a revised one. | [user-stories.md](references/user-stories.md) |
| BDD Scenarios | Stories approved, with acceptance criteria defined, no scenarios yet; or scenarios drafted, not yet approved: finish their review and approval. | Scenarios approved and covering the acceptance criteria. Evidence: every platform-level scenario file the change adds or revises has its own whole-file delta entry, `ADDED` for a file new to the feature root, `MODIFIED` for a revised one; app-local scenario files under `apps/{surface}/docs/features/{feature}/scenarios/` are written before promotion and accounted for separately, in the delta's `## App-local scenario files` section. | [bdd-scenarios.md](references/bdd-scenarios.md) |
| Promotion | Approved change in `shaping/` (PRD, TRD, stories and scenarios all approved), not yet ratified, even when its code has already shipped. | The maintainer merges the promotion PR, which moves the change to `features/{feature}/changes/{change}/`; the merge is ratification and its approval record, and implementation never starts before it. Evidence, in the PR body: the change on the default branch in `shaping/` first; the collision check; the overlap check and the design-level open-questions check, both run again just before the merge; and the promotion review. The PR also lists each app-local scenario file the change adds or changes. | [ratification.md](references/ratification.md), [promotion-review.md](references/promotion-review.md) |
| Handoff | Ratified change in `features/{feature}/changes/`, handoff not sent. | Do not start implementation until the handoff has been sent. Send it once no implementation-level question is open: `python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product {feature}/{change} --level implementation` exits 0; if it lists questions, triage them with the maintainer ([open-question-triage.md](references/open-question-triage.md)). | [implementation-handoff.md](references/implementation-handoff.md) |
| Implementation | Handoff sent, needs implementation. | Not this skill's: `delivery-engineering`, or the project's own workflow, takes the sent handoff. Run idea discovery first and give it the report. | [implementation-handoff.md](references/implementation-handoff.md) |
| Release Check | About to fire the ship signal for a ratified change, or to execute a step in the delivery plan. | Do not fire the ship signal until the release-level check passes: `python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product {feature}/{change} --level release` exits 0. Do not execute a delivery-plan step until the same check on the step passes: `python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product roadmap.md#broader-rollout --level release`. When the step fires a change's ship signal, run both checks. Whoever fires the signal runs them; when merging the implementation PR is the signal, the implementation workflow runs them before that merge. | [open-questions.md](references/open-questions.md), [pending folders](references/open-questions.md#while-modernization-is-in-progress) |
| Ship Signal and Canonization | Ship signal fired for a ratified change, or a shipped change waiting for canonization. | The Shipped entry in the feature log lands on the default branch before canonization starts; if one exists, reuse it. Opening the canonization PR waits for the maintainer's approval; the maintainer confirms each change in meaning, deferred item and rebased delta before it merges. Evidence: the coverage check and the base check, which runs again just before the merge. | [canonization.md](references/canonization.md) |
| Modernization | Specs written with version 0.1.0 of this skill (a PRD and TRD per feature folder edited in place, changelog tables, status fields, committed plans). | One modernization PR per feature folder, opened with the maintainer's approval. The maintainer rules on every mismatch and approves every retirement before it merges; work carried forward is not ratified and needs its own promotion PR. | [modernization.md](references/modernization.md) |
| Retrofit | A codebase whose features have no product docs, or specs only in other formats (Spec Kit, OpenSpec, design and plan files). | The maintainer approves the feature inventory before anything is seeded; that approval sets scope and ratifies nothing. Opening the retrofit PR waits for the maintainer's approval. The agent may recommend `wayfinder` but never invokes it. | [retrofit.md](references/retrofit.md) |

Supporting workflows run when their trigger arises inside the lifecycle. None of them moves a change to another stage.

| Workflow | Enter when | Gate, and the evidence it checks | Procedure |
|----------|------------|----------------------------------|-----------|
| Open-question triage | A check lists open questions that hold a change, or the maintainer asks to triage. | One question at a time, by blocking level; a deferral holds only with the maintainer's approval. | [open-question-triage.md](references/open-question-triage.md) |
| Tech decisions | A TRD needs a technology choice. | The maintainer approves the choice; it lands in the change's TRD, with an ADR when it is consequential. | [tech-decisions.md](references/tech-decisions.md) |
| Compliance research | A requirement or decision depends on a law, regulation, standard or platform policy. | Claims that land in a spec, TRD or ADR cite primary sources there. | [compliance-research.md](references/compliance-research.md) |
| Downstream comments | A decision affects work someone else owns later. | The skill drafts; posting waits for the maintainer's approval. | [downstream-comments.md](references/downstream-comments.md) |
| Feature tags | Code is written or reviewed for a ratified change; a feature is renamed, split, merged or dropped; or a project sets up the check. | `python3 "<skill-dir>/scripts/feature-tags.py" check` passes: every `@feature` tag and `features/<feature-id>/` path names a feature. | [feature-tags.md](references/feature-tags.md) |

## Implementation Boundary

This skill never plans or runs implementation. In Discovery and Design, run idea discovery first. Classify the work as a new feature, an incremental amendment, an evolution or migration, or a fundamental change; work on an existing feature is a change to that feature, never a competing feature directory, and its shaping document names it in front matter as `x-amends: {feature}`. Then invoke the `brainstorming` skill, overriding its hand-off: save the approved design as the change's shaping document in `docs/product/shaping/{feature}--{change}/`, then return control to this skill. The override ends there: this skill never invokes `writing-plans` or plans implementation, which belongs to the implementation workflow. Clear requirements may skip brainstorming only after the Foundation Gate passes, never the approved shaping document.

Execution plans stay out of Git: `delivery-engineering` uses the PR body as the plan, change-scoped design stays in the change's TRD, and ship order stays in the delivery plan (`roadmap.md`). Implementation findings stay with the implementation workflow; a product question it raises goes to the open-questions register.

## Stop Conditions

Stop and raise it with the maintainer when:

- a check lists open questions that hold the next gate: triage them before going on;
- implementation would violate `MUST NOT` language, weaken a constitutional principle, conflict with the approved vision, or exceed clear authority: a change of meaning is a revision of the ratified change (`references/changes-and-deltas.md`, Changing a ratified change);
- a write would overwrite a ratified document, or promotion hits a collision ([ratification.md](references/ratification.md#1-prepare-the-promotion-pr)): never overwrite;
- a feature spec, delta base or app-local file has drifted from what a check expects: the canonization guards refuse, and the maintainer reconciles.

## Context and Scripts

Requirements, User Stories and BDD Scenarios involve substantial writing. Delegate it to sub-agents that receive only the inputs their reference lists, and review their output with the human in the main context. Stay in the main context when the human wants to collaborate on the artifact, when the work fits comfortably, or when they ask to work through it together.

The scripts ship with the installed skill; `scripts/init.sh` does not copy them into the project. Run each one from the project root by its installed path, such as `python3 "<skill-dir>/scripts/open-questions.py" check docs/product`, where `<skill-dir>` is the directory that holds this skill's `SKILL.md`. Regenerate the OKF indexes with `python3 "<skill-dir>/scripts/okf-profile.py" index docs/product` whenever a document is added, moved or retitled (`okf-profile.py` needs PyYAML). While feature folders written with 0.1.0 await modernization, every index, check and `blocking` command takes one `--pending` for each: the rows of tables still in the 0.1.0 format are skipped, and valid rows there still count ([open-questions.md](references/open-questions.md#while-modernization-is-in-progress)).
