# Agent Guidance: Product Documentation

When creating or organizing product documentation in this directory, refer to [README.md](./README.md) for the documentation hierarchy, artifact types, directory structure, and boundary rules.

## Stages

Feature content lives in three stage directories, and a document's authority comes from its directory. Each has its own `AGENTS.md`; follow it.

- `ideas/` — early sketches with no requirements authority. Read an idea only when the task names it, or through idea discovery.
- `shaping/` — changes being worked out, including draft PRDs and TRDs. Tentative context for work on that feature; ADRs and contracts it links keep their own authority.
- `features/` — ratified changes and shipped feature specs. These are the requirements.

The maintainer moves an idea to `shaping/` when they start shaping it. A PRD is drafted in `shaping/`; merging the change's promotion PR ratifies it and moves it into `features/`. Code alone never admits a spec to `features/`.

## Key rules

- **Every PRD and TRD describes a change**, including a feature's first version. A change's PRD, TRD, deltas, user stories and platform-level scenarios are drafted under `docs/product/shaping/{feature}--{change}/` and live under `docs/product/features/{feature}/changes/{change}/` once ratified.
- **The feature spec** (`docs/product/features/{feature}/{feature}-spec.md` plus its facet specs) and the stories and scenarios at the feature root describe shipped behavior only, in durable tense. Only canonization of a shipped change changes their meaning.
- **Surface-specific scenarios** (those whose Given/When/Then language references a specific interaction model) belong under `apps/{surface}/docs/features/{feature}/scenarios/`.
- **Step definitions** (test automation) always belong under each app's test directory, never in `docs/`.
- Before creating the first feature PRD, confirm `docs/product/constitution.md` exists, is approved, and has version metadata.
- Before creating the first feature PRD, confirm `docs/product/vision.md` exists, is approved, and has version metadata.
- If either foundation document is missing, unapproved, or unversioned, complete the Foundation Gate before Requirements.
- The Foundation Gate blocks drafting a PRD, not ideas or shaping.
- Use the Constitution Grill before the Vision Grill when creating foundation documents.
- If product context lives at `docs/product/CONTEXT.md`, ensure root `CONTEXT-MAP.md` points to it so Matt-style `grill-with-docs` agents can discover it.
- Keep `docs/product/CONTEXT.md` limited to glossary and domain language. Put evidence, including the evidence behind an assumption, in research notes under `./research/`; put unresolved questions about the product's direction in `./open-questions.md`; and put decisions in ADRs.
- ADRs default to `docs/adr/` unless the repository already has an ADR convention.
- Every PRD must include a constitution alignment check against every current principle or standard in `./constitution.md` and a vision alignment check against `./vision.md`.
- Every TRD must reference its corresponding PRD.
- Every write to GitHub waits for the maintainer's approval: opening a PR, filing an issue, posting a comment, moving a board card. Show the exact content first.
- Record each open question in the open-questions table of the one document it concerns, with its blocking level, what it blocks and how it will be answered. Product-wide questions go in `./open-questions.md`.
- Research notes are immutable: a question about a research note's evidence goes in `./open-questions.md` or in the change it concerns, never in the note.
- Regenerate the index in `./open-questions.md` in the same PR that adds, defers, answers or moves a question.
- Use the existing feature directories as examples: `calendar-sharing/`, `event-reminders/`.

## When adding a new feature

1. Run idea discovery: a subagent reads `docs/product/ideas/` and reports ideas that bear on the work.
2. Classify the work: a new feature, an incremental amendment, an evolution or migration of an existing feature, or a fundamental change. Work on an existing feature is a change to that feature, never a competing feature directory.
3. Save the approved design as the shaping document in `docs/product/shaping/{feature}--{change}/`.
4. Confirm the Foundation Gate has passed before Requirements.
5. Draft `PRD.md`, then `TRD.md`, then the deltas under `deltas/`, in `docs/product/shaping/{feature}--{change}/`.
6. Add user stories under `docs/product/shaping/{feature}--{change}/stories/` and platform-level scenarios under `docs/product/shaping/{feature}--{change}/scenarios/`.
7. Write surface-specific scenarios under `apps/{surface}/docs/features/{feature}/scenarios/` before promotion.
8. Prepare the promotion PR with the product-development skill's ratification workflow (`references/ratification.md` in the installed skill). Run the collision check first: if the destination already exists, stop and ask instead of overwriting. Then run the overlap check, the design-level open-questions check and the promotion review, and show the maintainer the promotion PR's body.
9. With the maintainer's approval, open the promotion PR, which moves the change into `docs/product/features/{feature}/changes/{change}/` and lists each app-local scenario file the change adds or changes.
10. Run the overlap check and the design-level open-questions check again just before the promotion PR merges. Its merge ratifies the change.
11. Once the promotion PR merges, draft the handoff. Send it once the implementation-level open-questions check passes; filing it as the implementation issue waits for the maintainer's approval. Implementation starts only once the handoff has been sent.
12. Step definitions are created during implementation under the relevant app.
13. Before the project's ship signal fires, run the release-level open-questions check on the change. Before a delivery-plan step is executed, run it on the step.
14. When the ship signal fires, land a Shipped entry in the feature log on the default branch.
15. Then canonize the change with the product-development skill's canonization workflow (`references/canonization.md` in the installed skill): reconcile the deltas with what shipped, run the base check on the reconciled deltas, apply the reconciled deltas to the feature spec, move or write each story and platform-level scenario file they list at the feature root, as its outcome says, and archive the change under `changes/archive/` with the files that did not move. "Reconciling at canonization" in the installed skill's `references/changes-and-deltas.md` says which files move and which are written.

## Specification evolution

A change to requirements, stories or scenarios is drafted in `docs/product/shaping/{feature}--{change}/` and ratified by a promotion PR, like a new feature. Only edits that don't change meaning (typos, links, clarifications) go directly into ratified documents. PRDs and TRDs have no changelog: each feature's `log.md` records its history and reasons, and `features/log.md` records feature splits, merges and drops, dropped changes, and promotion PRs closed without merging. For evolution strategies per artifact type, consult the product-development skill's methodology (`docs/METHODOLOGY.md` in the installed skill).

## Project conventions

- Write times in requirements and scenarios in the member's own time zone, on a 24-hour clock.
- Call the people on a shared calendar members; the member who created it is its owner.
