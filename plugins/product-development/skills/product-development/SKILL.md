---
name: product-development
description: "Use when the user asks to create a feature, write a PRD or TRD, add user stories, write scenarios, create acceptance criteria, capture an idea, shape a change, run a spike, promote a change, ratify a change, review a promotion PR, triage open questions, draft or send the implementation handoff, draft downstream comments, make a tech decision, research compliance or standards, run the pre-ship Release Check, execute a delivery-plan step (for example a rollout), record a ship signal, canonize a shipped change, hand a ratified change to implementation, map change states to a project board, modernize specs written with version 0.1.0 of this skill, retrofit a codebase that has no specs, initialize product docs, set up product documentation, create, approve, amend, or validate a Product Constitution, run the Constitution Grill, create or maintain Product Vision, run a Vision Grill, or work anywhere in the product development lifecycle from project setup through canonization."
---

# Product Development Lifecycle

Guide features from idea to the implementation handoff, and keep each feature spec true once its changes ship. Implementation belongs to the implementation workflow, such as the `delivery-engineering` plugin. Human review gates each transition.

Use the terms in the skill's glossary, [CONTEXT.md](CONTEXT.md), exactly, in conversation and in the documents you write. Never use a word listed under _Avoid_ as a name for that entry's concept. The word stays correct when it names something else, such as the PRD or an implementation plan.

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
- A change to requirements, stories or scenarios is drafted in `shaping/{feature}--{change}/` and ratified by a promotion PR, like a new feature. Only edits that don't change meaning (typos, links, clarifications) go directly into ratified documents.
- Each stage directory has an `AGENTS.md` that says when agents read it and when they stay out.

## Feature Bundles and Changes

Each feature has a feature bundle, `docs/product/features/{feature}/`, inside the OKF bundle `docs/product/`.

- The **feature spec** describes shipped behavior only, and only canonization changes its meaning.
- A **change** is one bounded addition to or revision of the feature, including its first version. Every PRD and TRD describes a change, and its **deltas** list the spec units it adds, modifies or removes.
- The **feature log**, `log.md`, records the feature's history and reasons. Change events and their reasons go there, never in spec prose. The **lineage log**, `features/log.md`, records feature splits, merges and drops, dropped changes, and promotion PRs closed without merging.

A change's state comes from its path plus two recorded signals: Idea, Shaping, In review (promotion PR open), Ratified (in `changes/{change}/`), Shipped (still there, with a Shipped entry in the feature log), Canonized (in `changes/archive/`) or Dropped.

Details: [feature-bundles.md](references/feature-bundles.md) (layout, logs), [changes-and-deltas.md](references/changes-and-deltas.md) (the change contract), [okf-profile.md](references/okf-profile.md) (front matter, indexes), [METHODOLOGY.md](docs/METHODOLOGY.md) (how artifacts evolve).

## Foundation Gate

Never draft the first PRD until the constitution and the vision are both approved and versioned. The gate blocks drafting a PRD. It does not block ideas, discovery, design or other shaping work. By default the foundation comes first, the constitution before the vision. Every later PRD checks its alignment with both.

## Approvals

At each gate, run the review passes configured for it, then present the artifacts and the findings to the human. The human approves, requests changes or rejects; on changes, iterate and present again. A gate with no review passes configured is human-only, but the promotion review always runs ([review-configuration.md](references/review-configuration.md)).

The human approves in this order: the design; the PRD, before the TRD is written; the PRD and TRD, with their deltas, before stories; the stories; then the scenarios. The maintainer then ratifies the change by merging the promotion PR.

## GitHub Writes

The skill drafts; the maintainer approves. Every write to GitHub waits for the maintainer's approval: opening a promotion PR, filing the implementation issue, posting downstream comments, moving board cards, and any other issue, PR or comment.

- Show the exact content first. An approval covers the writes it names and no others.
- The rule holds whichever workflow writes, this skill or a GitHub helper.
- The maintainer merges promotion PRs; an agent never does.
- When the project tracks changes on a board, board moves follow repository events: one item per change, a "Spec state" field, and the repository wins over the board. Every board write needs the maintainer's approval ([board-mapping.md](references/board-mapping.md), [GitHub Projects](references/board-mapping-github-projects.md)).

## Route

Route by the gates already passed. A workflow starts only when its inputs are approved, and an unfinished artifact goes back to the workflow that produces it. The lifecycle is sequential: never run workflows in parallel. On entry, load the procedure in the row's last column, which holds the steps and commands.

A gate's open-questions check passes only when its command exits 0. While feature folders written with 0.1.0 await modernization, that is not enough: the maintainer must also read those folders' question tables and find no question that holds the target ([open-questions.md](references/open-questions.md#while-modernization-is-in-progress)).

| Workflow | Enter when | Gate, and the evidence it checks | Procedure |
|----------|------------|----------------------------------|-----------|
| Project Setup | `docs/product/`, a scaffold file (`README.md`, `AGENTS.md`, a stage `AGENTS.md` or `open-questions.md`) or the bundle root (`docs/product/index.md`) is missing; or the user asks to initialize or set up product docs. Runs once per project. | Skip only when every scaffold file and the bundle root exist. If only the bundle root is missing, resume at index generation. | [initialization.md](references/initialization.md#when-setup-runs-and-how-it-resumes) |
| Foundation workflow | The first PRD is next to be drafted and the constitution or vision is missing, unapproved or unversioned; or the user asks to create, update or approve either. | The Foundation Gate: the user approves `docs/product/constitution.md` (Constitution Grill), then `docs/product/vision.md` (Vision Grill), each with version metadata. Further foundation document types join only with the maintainer's approval, each with its own workflow. | [product-constitution.md](references/product-constitution.md), [product-vision.md](references/product-vision.md) |
| Ideas | An early idea to capture that nobody is shaping yet. | None: capture it in `docs/product/ideas/`; no discovery or design runs. | [idea-discovery-and-spikes.md](references/idea-discovery-and-spikes.md) |
| Discovery and Design | Shaping starts: a feature request or problem statement arrives to be shaped, the maintainer moves an idea to `shaping/`, discovery suggests the work may evolve an existing feature, one behavior exists in code with no spec, or clear requirements need documentation. | The design is approved before Requirements. Evidence: the change's shaping document in `docs/product/shaping/{feature}--{change}/`, with its provenance record. | [Discovery and Design](#discovery-and-design) below, then [idea-discovery-and-spikes.md](references/idea-discovery-and-spikes.md#idea-discovery) and [changes-and-deltas.md](references/changes-and-deltas.md#classifying-the-work) |
| Requirements | The design is approved and the Foundation Gate passes, and the PRD, TRD or deltas are missing, unfinished or unapproved. | The PRD is approved before the TRD is written, and both, with the deltas, before stories. Evidence: constitution and vision alignment; for an existing feature, its feature spec read first; one delta per feature spec document the change touches. | [requirements.md](references/requirements.md) |
| User Stories | The PRD, TRD and deltas are approved, and the stories are missing, unapproved or without acceptance criteria. | Stories approved, each with acceptance criteria. Evidence: every functional requirement in the PRD covered; every story file the change adds or revises has its own whole-file delta entry. | [user-stories.md](references/user-stories.md) |
| BDD Scenarios | The stories are approved, with acceptance criteria, and the scenarios are missing or unapproved. | Scenarios approved and covering the acceptance criteria. Evidence: every platform-level scenario file the change adds or revises has its own whole-file delta entry; app-local scenario files are written before promotion and listed separately in the delta. | [bdd-scenarios.md](references/bdd-scenarios.md) |
| Promotion | The change in `shaping/` has its PRD, TRD, stories and scenarios all approved and is not yet ratified, even when its code has already shipped. | The maintainer merges the promotion PR. The merge is ratification and its approval record, and implementation never starts before it. Evidence, in the PR body: the change was on the default branch in `shaping/` first; the collision check; the overlap check and the design-level open-questions check, both run again just before the merge; the promotion review; and the app-local scenario files the change adds or changes. Regenerate and commit the indexes before the review. On a GitHub Projects board, also [check that the PR closes no issue](references/board-mapping-github-projects.md#closing-references), when it opens or reopens and again just before the merge. | [ratification.md](references/ratification.md), [promotion-review.md](references/promotion-review.md) |
| Handoff | A ratified change is in `features/{feature}/changes/` and its handoff is not sent. | Never start implementation before the handoff is sent. Send it only when the implementation-level open-questions check on the change passes. | [implementation-handoff.md](references/implementation-handoff.md) |
| Implementation | The handoff is sent and the change needs implementation. | Not this skill's: `delivery-engineering`, or the project's own workflow, takes the sent handoff. Run idea discovery first and give it the report. | [implementation-handoff.md](references/implementation-handoff.md), [idea-discovery-and-spikes.md](references/idea-discovery-and-spikes.md#idea-discovery) |
| Release Check | Someone is about to fire the ship signal for a ratified change, or to execute a step in the delivery plan. | Never fire the ship signal until the release-level open-questions check on the change passes. Never execute a delivery-plan step until the same check on the step passes. When the step fires a change's ship signal, both must pass. Whoever fires the signal runs the checks; when merging the implementation PR is the ship signal, the implementation workflow runs them before that merge. | [open-questions.md](references/open-questions.md#the-release-check) |
| Ship Signal and Canonization | The ship signal fired for a ratified change, or a shipped change waits for canonization. | The Shipped entry in the feature log lands on the default branch before canonization starts; if one exists, reuse it. The maintainer approves opening the canonization PR, and confirms each change in meaning, deferred item and rebased delta before it merges. Evidence: the coverage check, and the base check, which runs again just before the merge. | [canonization.md](references/canonization.md) |
| Modernization | Specs were written with version 0.1.0 of this skill: a PRD and TRD per feature folder edited in place, changelog tables, status fields, committed plans. | One modernization PR per feature folder, opened with the maintainer's approval. The maintainer rules on every mismatch and approves every retirement before it merges. Work carried forward is not ratified and needs its own promotion PR. | [modernization.md](references/modernization.md) |
| Retrofit | A codebase's features have no product docs, or specs only in other formats (Spec Kit, OpenSpec, design and plan files). | The maintainer approves the feature inventory before anything is seeded; that approval sets scope and ratifies nothing. The maintainer approves opening the retrofit PR. The agent may recommend `wayfinder` but never invokes it. | [retrofit.md](references/retrofit.md) |

Supporting workflows run when their trigger arises inside the lifecycle. None of them moves a change to another stage.

| Workflow | Enter when | Gate, and the evidence it checks | Procedure |
|----------|------------|----------------------------------|-----------|
| Spikes | A shaping question needs a prototype to answer it, or the user asks for a spike. | Its code never admits a spec. An unattended spike keeps a decision ledger for the maintainer's review, and every entry lands in a lasting document before the ledger is deleted. | [idea-discovery-and-spikes.md](references/idea-discovery-and-spikes.md#spikes) |
| Open-question triage | A check lists open questions that hold a change, or the maintainer asks to triage. | One question at a time, by blocking level. A deferral holds only with the maintainer's approval. | [open-question-triage.md](references/open-question-triage.md) |
| Tech decisions | A TRD needs a technology choice. | The maintainer approves the choice; it lands in the change's TRD, with an ADR when it is consequential. | [tech-decisions.md](references/tech-decisions.md) |
| Compliance research | A requirement or decision depends on a law, regulation, standard or platform policy. | Claims that land in a spec, TRD or ADR cite primary sources there. | [compliance-research.md](references/compliance-research.md) |
| Downstream comments | A decision affects work someone else owns later. | The skill drafts; posting waits for the maintainer's approval. | [downstream-comments.md](references/downstream-comments.md) |
| Feature tags | Code is written or reviewed for a ratified change; a feature is renamed, split, merged or dropped; or a project sets up the check. | The feature-tag check passes: every `@feature` tag and feature path names a feature. | [feature-tags.md](references/feature-tags.md) |

## Discovery and Design

1. Run idea discovery.
2. Classify the work as a new feature, an incremental amendment, an evolution or migration, or a fundamental change. Work on an existing feature is a change to that feature, never a competing feature directory, and its shaping document names the feature in front matter as `x-amends: {feature}`.
3. Invoke the `brainstorming` skill, but override its hand-off: save the approved design as the change's shaping document in `docs/product/shaping/{feature}--{change}/`, then return control to this skill. This skill never invokes `writing-plans`.

Clear requirements may skip brainstorming, but only after the Foundation Gate passes. They never skip the shaping document: write them as the change's shaping document, provenance record included, and get the maintainer's approval of it as the design.

## Implementation Boundary

This skill never plans or runs implementation. Execution plans stay out of Git: `delivery-engineering` uses the PR body as the plan, change-scoped design stays in the change's TRD, and ship order stays in the delivery plan (`roadmap.md`). Implementation findings stay with the implementation workflow; a product question it raises goes to the open-questions register.

## Stop Conditions

Stop and raise it with the maintainer when:

- a check lists open questions that hold the next gate: triage them before going on;
- implementation would violate `MUST NOT` language, weaken a constitutional principle, conflict with the approved vision, or exceed clear authority: a change of meaning is a [revision of the ratified change](references/changes-and-deltas.md#changing-a-ratified-change);
- promotion hits a collision, or the promotion move would overwrite a ratified document: never overwrite during promotion ([ratification.md](references/ratification.md#1-prepare-the-promotion-pr));
- a feature spec, delta base or app-local file has drifted from what a canonization check expects: apply nothing, and the maintainer reconciles it ([canonization.md](references/canonization.md#2-base-check)).

## Context and Scripts

Delegate the heavy writing of Requirements, User Stories and BDD Scenarios to sub-agents that receive only the inputs their reference lists; review their output with the human in the main context. Stay in the main context when the human wants to work through the artifact together, or when the work fits comfortably.

The scripts ship with the installed skill; `scripts/init.sh` does not copy them into the project. Run each one from the project root by its installed path, such as `python3 "<skill-dir>/scripts/open-questions.py" check docs/product`, where `<skill-dir>` is the directory that holds this skill's `SKILL.md`.

Whenever a document is added, moved or retitled, regenerate the OKF indexes with `python3 "<skill-dir>/scripts/okf-profile.py" index docs/product` (needs PyYAML). While feature folders written with 0.1.0 await modernization, give every index, check and `blocking` command one `--pending` for each.
