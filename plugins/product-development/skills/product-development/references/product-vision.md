# Product Vision

## Purpose

Use this reference to create, approve, version, maintain, and apply `docs/product/vision.md` as the product north star for the product-development lifecycle.

The vision is a short core that should rarely change: the product's spirit, who it is for, the problems it solves, its principles, its north-star metric and what the product is not. Material that changes more often lives in companion documents linked from it. The vision is not a feature PRD, roadmap, backlog, business plan, architecture decision record, or glossary.

## When to use this reference

Use this reference when:

- `docs/product/vision.md` is missing.
- The user asks to create, review, update, or supersede the product vision.
- The agent is about to create the first feature PRD.
- A proposed PRD, TRD, story, scenario, implementation plan, or delivery result appears to change strategic product direction.
- A product-planning task needs to check alignment with the approved vision.

## Foundation Gate before first PRD

First feature PRD work is blocked until both foundation documents exist and are approved:

- `docs/product/constitution.md` — approved product governance principles with version metadata.
- `docs/product/vision.md` — approved, versioned product north star.

Do not draft the first feature PRD while either document is missing, unapproved, or unversioned. The Foundation Gate blocks drafting a PRD, not ideas or shaping. Clear requirements may skip brainstorming only after the Foundation Gate passes; they still need an approved shaping document before Requirements.

Run the Vision workflow after Product Constitution approval. The vision must reconcile against the approved constitution and cannot weaken constitutional principles.

## Preferred dependency: grill-with-docs

Use `grill-with-docs` when it is installed. It is the preferred dependency for interview discipline, repo-aware questioning, and context/ADR coordination.

Keep the user interview in the main context because it is one-question-at-a-time and requires tight collaboration. Answer from repo evidence instead of asking the user when the answer is discoverable from project files, source artifacts, existing docs, tickets, or linked research.

The product-development skill still owns the product artifact rules:

- Product vision lives at `docs/product/vision.md`.
- Approved immutable versions live under `docs/product/visions/`.
- Product glossary/domain context, when needed, lives at `docs/product/CONTEXT.md`.
- ADRs default to `docs/adr/` unless the repository already uses another ADR convention.

## If grill-with-docs is missing

Notify the user up front that `grill-with-docs` is not installed and recommend installing it before continuing. Explain that it improves the interrogation and helps keep context/ADR updates compatible with repo docs.

Continue with the fallback workflow only if the user declines installation or explicitly asks to proceed without it. In fallback mode, preserve the same rules: one question at a time, repo evidence first, source-labeled synthesis, red-team review, and explicit user ratification before approval.

## Vision Grill workflow

1. Inspect repo evidence: existing product docs, README files, source artifacts, tickets, design docs, research notes, roadmap material, architecture docs, and prior decisions.
2. Check whether `grill-with-docs` is installed and handle the dependency behavior above.
3. Build a research synthesis before drafting the vision. Label each material claim as one of:
   - `Source-backed` — directly supported by repo/source evidence.
   - `User-stated` — stated by the user in the interview.
   - `Assumption` — plausible but thinly evidenced.
   - `Open question` — unresolved and not safe to treat as true.

   The synthesis holds the provenance: who said what, and where. With the user's approval it is saved as a research note. Its labels never appear in the vision, and its open questions go to the open-questions register.
4. Ask only for information that cannot be reasonably discovered from repo evidence. Ask one question at a time.
5. Draft candidate vision material from the evidence and interview answers.
6. Steer material that belongs outside the core to its own document as it comes up: ship order to the delivery plan, market context and evidence to a research note, surface experience, architecture direction and business goals to a companion document, governing rules to the constitution, and unresolved items to the open-questions register. Tell the user where each piece goes. The core keeps only its six parts.
7. Run a source-evidence pass. If evidence is thin, label the item as an assumption instead of inventing certainty.
8. Run a red-team review that challenges target users, problem framing, differentiation, principles, what the product is not, the north-star metric, business constraints, and assumptions.
9. Revise the draft and present the vision, its companion documents, research notes, register entries, the research synthesis, red-team findings, and any proposed side-effect docs for user ratification.
10. Write or update `docs/product/vision.md` and its companion documents only after the user approves the content and version.

## Core vision

`docs/product/vision.md` is the core vision: six parts that should rarely change. Template: `templates/documents/vision.md.tmpl`.

- **Spirit**: What future does the product create, and why does it matter?
- **Who it is for**: Which people does the product serve? A few lines; segment detail is market context and goes in a research note.
- **Problems it solves**: Which jobs, pains and desired outcomes does the product address? The evidence for them lives in research notes, linked from here.
- **Principles**: Which durable rules guide product, design and engineering tradeoffs?
- **North-star metric**: Which single outcome measure shows the product moving toward its spirit?
- **What the product is not**: Which boundaries stop scope creep, such as products it will not become and needs it will not serve?

Keep each part short. The vision ends with a list of links to its companion documents and holds nothing else: no roadmap, backlog, business plan, surface detail or architecture. It has no Open Questions section. Questions about the product's direction go in the open-questions register, `docs/product/open-questions.md` (`references/open-questions.md`).

Use these as prompts. Do not paste long guide explanations into the operational vision reference or normal product vision drafts.

## The Decided label

A statement the maintainer has decided starts with a **Decided:** label, so readers can tell a settled choice from an aspiration:

```markdown
- **Decided:** The product never shows advertising.
- Any group can plan an event in under a minute.
```

The first is a settled choice. The second is an aspiration the product works toward. Approving the vision approves both; the label says which kind each statement is.

Provenance, meaning who said a statement and where, goes in research notes, not in the vision. The vision states the decision; a research note, such as the saved Vision Grill synthesis, records who made it, when and where.

## Companion documents

Material that changes more often than the core moves to its own documents, each linked from the vision:

| Content | Home |
| --- | --- |
| Ship order and conditions | `roadmap.md`, OKF type `delivery-plan` |
| Market context, positioning, segments, competitors | `research/`, OKF type `research-note` |
| Experience by surface, multi-surface philosophy, architecture direction | Companion documents linked from the vision, or engineering docs outside `docs/product/` |
| Business goals and constraints | A companion document, or the constitution when a constraint is a governing rule |
| Open questions | The open-questions register, `docs/product/open-questions.md` |

A companion document sits beside the vision as `docs/product/vision-{topic}.md`, such as `vision-surfaces.md` or `vision-business.md`. It uses OKF type `vision` with the tag `companion`, so the closed type list stays as it is:

```yaml
---
type: vision
title: Experience by surface
description: How the vision plays out on each surface the product ships on.
status: stable
tags:
- companion
---
```

A companion opens with a link back to the vision and must agree with it. A companion is not versioned with the vision: the maintainer approves each change to it, and a change that would contradict the core waits for a new vision version. Architecture direction that engineering owns goes in engineering docs outside `docs/product/`, such as ADRs, which the vision links as external links. A constraint that is a governing rule goes in the constitution through a constitution amendment (`references/product-constitution.md`).

The delivery plan, `docs/product/roadmap.md` (type `delivery-plan`), is the product's intended order of what ships, with the conditions each step must meet. It holds no tasks or owners. Each step is a `##` heading, so a release-level open question can name the step by path and anchor, such as `roadmap.md#invitation-expiry`:

```markdown
## Invitation expiry

- Ships: invitations that lapse after a set period.
- Conditions: organizers can see who has not answered.
```

## Market context research note

Market context goes in `docs/product/research/` as research notes, OKF type `research-note`, linked from the vision where they support a core part. Positioning, segments, competitive alternatives, purchase blockers and go-to-market assumptions each fit there, as one note or several. Research notes are not scaffolded: suggest one when market material comes up, in the Vision Grill or anywhere else.

Each document keeps its own material:

- The vision keeps the durable thesis and a short "who it is for".
- The constitution keeps governing rules.
- Feature specs keep behavior.
- A PRD or TRD keeps its change's requirements and links only to the evidence relevant to that change; the research note holds the general market context.
- The delivery plan, `roadmap.md`, keeps ship order and conditions.

A research note is dated and superseded, never edited in place. Name it `research/YYYY-MM-DD-{topic}.md`, dated when its evidence was gathered. When the evidence changes, write a new note that opens with `Supersedes: [<older note>](<older note file>)` and point the vision's links at it. The older note stays as written, the record of what was known then.

Outline:

```markdown
---
type: research-note
title: Market context
description: Segments, positioning and alternatives for a shared-calendar product.
status: stable
tags:
- market-context
---

# Market context

## Segments

Who adopts the product: the first market and the next ones to expand into.

## Positioning

Where the product fits, for whom, and what sets it apart.

## Competitive alternatives

What people use instead today, including workarounds and doing nothing.

## Purchase blockers

What stops someone in a target segment from adopting.

## Go-to-market assumptions

How the product expects to reach people, and the launch-market hypotheses. An assumption a decision depends on is also an open question in the register.

## Sources

The source behind each claim: who said it, where and when.
```

The [modernization](modernization.md) and [retrofit](retrofit.md) workflows route market details found in old documents to research notes before those documents retire.

## Splitting an existing vision

A vision written to the earlier eleven-part anatomy, or one that has grown into a roadmap or business plan, is split into the core and its companions. Each earlier part moves as follows:

| Earlier part | Moves to |
| --- | --- |
| Executive vision statement | Spirit |
| Target users and customer segments | Who it is for, in a few lines; segment detail to a market-context research note |
| Core problems and user needs | Problems it solves; the evidence to research notes |
| Value proposition and differentiation | Spirit and Problems it solves; competitors and differentiation to a market-context research note |
| Platform principles | Principles |
| Experience vision by surface | A companion, such as `vision-surfaces.md` |
| Multi-surface design philosophy | The same companion |
| Architecture vision | A companion, or engineering docs outside `docs/product/` |
| Success metrics and north star metric | North-star metric; supporting metrics to delivery-plan conditions or a business companion |
| Business goals and constraints | A companion, such as `vision-business.md`, or the constitution when a constraint is a governing rule |
| Open questions and assumptions | The open-questions register, each with a blocking level and resolution method; the evidence behind an assumption to a research note |
| Roadmap, phases or release order | `roadmap.md` |
| Source labels and provenance | Research notes |

"What the product is not" is new. Draft it from the old vision's exclusions and non-goals, and ask the maintainer for anything missing. Add the Decided label to each statement the maintainer confirms as settled.

If the old vision has an Open Questions table, move each live question to the register, `docs/product/open-questions.md`, as a new row with the register's next never-issued ID, or to the document it now concerns. Keep each row's Blocks targets, except `this document`: in the vision it meant the vision, and in the new home it would name that document instead. Replace it with what the question holds, such as `vision.md`, a change as `{feature}/{change}` or a delivery-plan step, and ask the maintainer when that is unclear. Rebase the row's outgoing relative links so they resolve from its new document, and point a bare `#oq-N` link, which meant a row in the vision, at that question's new row. Update every link that pointed at `vision.md#oq-N`, such as a `Deferred from` back-link, to the new row, and run `python3 "<skill-dir>/scripts/open-questions.py" index docs/product` from the project root in the same PR, where `<skill-dir>` is the directory that holds this skill's `SKILL.md`, with one `--pending` for each feature folder written with 0.1.0 that awaits modernization ([While modernization is in progress](open-questions.md#while-modernization-is-in-progress)). The archived copy keeps its table as history: the script leaves snapshot tables out of the index and the checks, so a question there no longer blocks anything.

Present the slimmed vision together with its companions, research notes, delivery plan and register entries, and show where each part of the old vision went, so nothing is dropped without the maintainer seeing it. The maintainer approves the slimmed vision as a new version, and the old one stays archived under `docs/product/visions/`, following the version rules below: a split that keeps the strategic meaning is a minor version, and one in which the maintainer changes direction is a major version. Moving a constraint into the constitution is a constitution amendment, approved separately through the Product Constitution workflow.

## Versioning and approval

Every approved `docs/product/vision.md` opens with OKF front matter (see [okf-profile.md](okf-profile.md#front-matter)), then the title and explicit approval metadata:

```md
---
type: vision
title: Product vision
description: "<One sentence: where the product is going and for whom.>"
status: stable
---

# Product Vision

Version: 1.0.0
Status: Approved
Approved: YYYY-MM-DD
Supersedes: None
Snapshot: [visions/vision-v1.0.0.md](visions/vision-v1.0.0.md)
```

OKF `status` follows the path, not the approval: the current `docs/product/vision.md` is `stable`, and every immutable copy in `docs/product/visions/` is `deprecated`, the copy of the current version included. Write each copy with `status: deprecated`; the body's `Status: Approved` line still records its approval.

Version rules:

- Initial approved vision is `1.0.0`.
- Patch versions are for non-strategic wording fixes.
- Minor versions are for material clarifications that preserve strategic direction.
- Major versions are for strategic pivots.
- Approved strategic meaning is immutable.
- Pivots supersede prior approved versions; they do not silently rewrite history.
- Immutable approved copies live under `docs/product/visions/vision-vX.Y.Z.md`.
- `docs/product/vision.md` is the current pointer containing the latest approved version. Its `Snapshot:` line links this version's archived immutable copy; its `Supersedes:` line links the previous version's copy, or says `None`.
- When superseding, archive the old approved version, update supersession metadata, and then update `docs/product/vision.md` to the new approved version.
- A snapshot sits one directory down from `vision.md`, so rebase each relative link in the copy when you create it: `research/…` becomes `../research/…`, `roadmap.md` becomes `../roadmap.md`, and a link into `visions/` loses that prefix. Set the copy's `status` to `deprecated`, as the OKF profile requires for history (`references/okf-profile.md`). This is a manual step: no script checks links in a snapshot, so a stale snapshot link never fails a check.

The source guide describes the product vision as a living document. In this skill, the immutable-plus-supersede strategy overrides that language for approved strategic meaning. The vision can evolve, but approved strategic meaning changes through versioned supersession.

## Context and ADR coordination

Artifact boundaries:

- `docs/product/vision.md`: the core vision: spirit, who it is for, problems it solves, principles, north-star metric, and what the product is not.
- Vision companion documents (`docs/product/vision-{topic}.md`): experience by surface, architecture direction, business goals and constraints.
- `docs/product/roadmap.md`: the delivery plan, ship order and conditions.
- `docs/product/research/`: research notes, including market context, evidence and provenance.
- `docs/product/open-questions.md`: product-wide open questions, including those about the product's direction.
- `docs/product/CONTEXT.md`: product-domain glossary and domain-language guidance only. Do not use it as a requirements scratchpad.
- ADRs: decisions and rationale that need durable decision records. Use `docs/adr/` by default unless the repository already has another ADR convention.

The evidence behind an assumption belongs in a research note, and an unchecked assumption a decision depends on is an open question in the register. Decisions belong in ADRs, or in the vision with the Decided label when they are product direction. Glossary/domain-language guidance belongs in `docs/product/CONTEXT.md`.

If product context is not root-level and `docs/product/CONTEXT.md` exists or is proposed, root `CONTEXT-MAP.md` should point to it so Matt-style `grill-with-docs` agents can discover the product context.

Do not silently write side-effect docs during the interview. User approval is required before writing `CONTEXT-MAP.md`, `docs/product/CONTEXT.md`, or ADR side-effect docs unless the user explicitly asks for inline updates.

Before presenting final drafts, reconcile terminology across `vision.md`, `CONTEXT.md`, and ADRs. If they would define conflicting terms or decisions, ask the user to choose.

## Ongoing use during planning and delivery

Reference the approved vision during:

- PRD creation: verify who it is for, the problems it solves, principles, what the product is not, and the north-star metric align with `docs/product/vision.md`, and surface expectations with its companions.
- TRD creation: verify architecture choices support the principles and any architecture-direction companion without smuggling strategic pivots into implementation detail.
- User stories and scenarios: verify user intent and acceptance criteria trace to source-backed needs and the approved direction.
- Implementation planning: include checks for relevant principles, surface expectations, and metrics.
- Delivery validation: ask whether shipped behavior moved the product toward the north star, contradicted any principle, or exposed assumptions that need follow-up.

If planning or delivery reveals a strategic mismatch, stop the downstream artifact and update or supersede the vision first.

## Maintenance and maturity

Review the vision at major planning moments, after meaningful research, when entering new surfaces or markets, and when PRDs repeatedly expose strategic tension.

Use the maturity model from the source guide as an operating check:

- Initial: vision exists but has weak evidence or limited team adoption.
- Defined: vision is approved and versioned, and its evidence is in research notes.
- Operationalized: PRDs, TRDs, implementation plans, metrics, and delivery reviews trace back to the vision.
- Transformational: the vision consistently drives roadmap choices, product identity, and strategic pivots.

Do not use maturity review as permission to edit approved meaning in place. Use patch, minor, or major versioning according to the rules above.

## Source guide

The full source archive is preserved at [source/vision-document-guide.md](source/vision-document-guide.md).

Consult it when exact worksheet language, detailed anatomy guidance, anti-patterns, maturity model detail, or source fidelity is needed. Its eleven-part anatomy predates the core vision: in this skill, the core and companion documents above replace it, and the guide's worksheets serve the core part or companion each topic now belongs to. Normal product-development work should start with this operational reference and load the source guide only for deeper detail.
