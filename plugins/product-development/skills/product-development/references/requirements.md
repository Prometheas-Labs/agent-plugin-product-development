# Requirements (PRD + TRD)

## Inputs

- Approved shaping document from Discovery and Design, in `docs/product/shaping/{feature}--{change}/`
- For a change to an existing feature, its feature spec in `docs/product/features/{feature}/`: the feature overview `{feature}-spec.md` and the facet specs the change touches
- `docs/product/constitution.md` - approved governance principles with version metadata. Required before the first PRD.
- `docs/product/vision.md` - approved, versioned product north star. Required before the first PRD.

If this is the first PRD and either foundation document is missing, unapproved, or unversioned, stop and run the Foundation workflow before drafting requirements. The Foundation Gate blocks drafting a PRD, not ideas or shaping.

Later PRDs must still load the approved, versioned constitution and approved, versioned vision for alignment checks.

### Writing sub-agents

Delegate each draft to a sub-agent with only the inputs it needs; the main context reviews the result with the maintainer and iterates:

| Draft | Sub-agent receives | Sub-agent returns |
|-------|--------------------|-------------------|
| PRD | Shaping document, constitution, vision and its companion documents, if any, this reference, the feature spec of the feature it amends, if any | PRD written to disk |
| TRD | Approved PRD, constitution, vision and its companion documents, if any, this reference, the feature spec of the feature it amends, if any | TRD written to disk |
| Deltas | Approved PRD and TRD, the feature spec, [changes-and-deltas.md](changes-and-deltas.md) | Delta files written to disk |

If the PRD would change strategic direction, stop and supersede the vision before writing the PRD.

## Output Location

```
docs/product/shaping/{feature}--{change}/
├── PRD.md
├── TRD.md
└── deltas/
    └── {facet}.delta.md
```

Draft the PRD, the TRD and the deltas in `shaping/`. They are tentative until the change's promotion PR merges, which ratifies the change and moves it into `docs/product/features/{feature}/changes/{change}/`. Code alone never admits a spec: a PRD written for behavior that already exists in code is still drafted here and promoted.

Requirements live at platform level: they describe what the product does regardless of surface.

The PRD defines *what*; the TRD defines *how*. Present the PRD for the maintainer's approval before writing the TRD, so no architectural work is wasted if the requirements shift. The TRD, and then the deltas, are approved before User Stories starts. Run the review passes configured for this gate first ([review-configuration.md](review-configuration.md)).

Every PRD and TRD describes a change, including a feature's first version. They describe that change only, never the whole feature: the feature spec holds what the feature does. See `references/changes-and-deltas.md`.

## Tense

A PRD and a TRD are the dated record of one change. They describe work that has not shipped when they are written, so planning tense is correct in them: "Invitations will expire after 14 days", "Create `src/invitations/expire-invitations.ts`". They are not re-tensed after the change ships. Canonization moves the change to the change archive, where the same text reads as history.

The feature spec and the delta text that canonization applies to it use durable tense instead (`references/feature-bundles.md`). Change events, such as "replaces X" or "added Y", go in the feature log, never in spec prose.

## PRD Structure

The Product Requirements Document describes **what** and **why**.

### Required sections

1. **Header** — front matter (`type: prd`, `title`, `description`, and the OKF `status` that follows from the path), then the feature ID, the change name, created date, implementation service
2. **Problem** — what problem this solves, why it matters now
3. **Goal** — one-sentence summary of the desired outcome
4. **Provenance** — the shaping document's provenance record, carried forward: current artifacts, affected consumers, compatibility constraints, decisions (who decided what, and when), evidence with the claim each source supports, rejected alternatives, and non-goals and boundaries (the scope and refactors the delivery team must leave out). See `references/changes-and-deltas.md`
5. **User Stories** — numbered (US-1, US-2, ...) with acceptance criteria per story
6. **Requirements** — functional (FR-*) and non-functional (NFR-*) in table format with priority (Must/Should/Could). These are the requirements this change adds or revises. Their IDs are the feature's spec-unit IDs: a revised requirement keeps its ID, and a new one takes the next free number for its prefix, so each requirement traces to the unit its delta writes
7. **Privacy Model** — what data is collected, what is never collected, consent model
8. **Success Metrics** — measurable criteria with pass/fail or target values
9. **Constitution Alignment** — table checking every current constitutional principle or standard with PASS/RISK/FAIL/N/A
10. **Vision Alignment** — explicit check that who it is for, the problems it solves, principles, what the product is not and the north-star metric match approved `docs/product/vision.md`, and that surface expectations match its companion documents
11. **Open Questions** — the change's unchecked assumptions and undecided choices, in the open-questions table below

### Open questions table

The PRD and the TRD each end with an `## Open Questions` section holding this table. Each row starts with the question's anchor, names what the question blocks and how it will be answered, and records a deferral with its approval. Consult `references/open-questions.md` for the blocking levels, resolution methods, deferral rule and homes.

| ID | Question | Blocking level | Blocks | Resolution | Deferred to | Approval |
|----|----------|----------------|--------|------------|-------------|----------|
| <a name="oq-1"></a>OQ-1 | [The undecided choice or unchecked assumption] | design / implementation / release / none yet | this change | research / spike / maintainer decision / measurement after shipping | — | — |

A question about the whole product goes in `docs/product/open-questions.md` instead. An answered question leaves the table. Its answer goes into the PRD, TRD or delta of the change that settles it. Use an ADR or a Decision entry in the feature log only when no change record holds the answer ([When a question is answered](open-questions.md#when-a-question-is-answered)).

### Constitution alignment check

Every PRD must validate against the actual approved `docs/product/constitution.md`.

Use this table shape:

| Principle or Standard | Status | Notes |
|-----------------------|--------|-------|
| [Current constitution item] | PASS/RISK/FAIL/N/A | Evidence, mitigation, or N/A justification |

Rules:

- Evaluate every current constitutional principle or standard.
- Use N/A only when the item truly does not apply; include a short justification.
- RISK requires mitigation, amendment discussion, or decision not to proceed.
- FAIL against the constitution blocks the PRD until explicit constitution amendment, supersession approval, or decision not to proceed.
- Do not mitigate a constitutional FAIL inside the PRD.
- If `docs/product/constitution.md` is missing and this is the first PRD, stop for Foundation Gate.
- If `docs/product/constitution.md` exists but lacks approval or version metadata, ask the user whether to ratify or migrate it before proceeding.
- If `docs/product/vision.md` exists but lacks approval or version metadata, ask the user whether to ratify or migrate it before proceeding.

## TRD Structure

The Technical Requirements Document describes **how**, architecturally.

### Required sections

1. **Header** — front matter (`type: trd`, `title`, `description`, and the OKF `status` that follows from the path), then the feature ID, the change name, a link to the change's PRD, created date, implementation service/library
2. **Architecture Overview** — ASCII diagram showing component relationships and data flow
3. **Directory Structure** — exact file tree showing where this change's code lives
4. **Design Rationale** — why this architecture (vendor-agnostic facades, shared instances, etc.)
5. **Dependencies** (change-scoped plan) — packages this change adds and removes, with versions and purpose, and dependencies it deliberately leaves out
6. **Files** (change-scoped plan) — tables for Create, Modify, and Remove with file paths and purpose/change description for this change
7. **Public API** — TypeScript signatures for the feature's public interface, with usage examples
8. **Data Storage** — database keys, schemas, defaults (if applicable)
9. **Vendor Configuration** — SDK configuration, API keys, options (if applicable)
10. **Testing Strategy** — unit tests (with specific test cases) and manual verification steps
11. **Risks and Mitigations** — table with likelihood, impact, and mitigation per risk
12. **Open Questions** — the technical questions this change leaves open, in the open-questions table (see the PRD's [open questions table](#open-questions-table) and `references/open-questions.md`)

Dependencies and Files are change-scoped plans. They say what this change will add, remove, create and modify, and they stay in the change's TRD as that change's plan. Once the change ships, the manifest and the code are the source of truth, and the archived TRD reads as the record of what the change planned. The feature spec holds no file lists and no add-and-remove dependency tables. A current dependency or footprint map, where a project wants one, belongs in engineering documentation outside `docs/product/`.

### Design principles

- **Vendor-agnostic facades** — app code imports from `lib/services/{feature}/`, never from vendor modules directly
- **Vendor wiring behind facades** — all vendor-specific code lives under `lib/services/vendor/{vendor}/`
- **Explicit file paths** — every file to create, modify, or remove is listed with its exact path
- **Testable** — every behavior has a corresponding test case listed

## Quality Criteria

A PRD is ready for User Stories when:
- Every current constitutional principle or standard is PASS or N/A with justification; RISK has resolved mitigation or an approved amendment path; FAIL is not present
- Vision alignment is explicit: who it is for, the problems it solves, principles, what the product is not and the north-star metric are consistent with approved `docs/product/vision.md`, and surface expectations with its companion documents
- User stories name their personas, and each persona is defined in the PRD
- User stories have clear acceptance criteria
- Functional requirements are prioritized
- Privacy model is explicit about what is and isn't collected
- Every open question has a blocking level, a target and a resolution method; `none yet` is fine until promotion
- Provenance names the affected consumers, compatibility constraints, decisions with who made them and when, evidence with the claim each source supports, rejected alternatives, and non-goals and boundaries for the delivery team

Deltas are ready when:
- Every requirement the PRD adds, revises or removes has a delta entry with the same ID
- Every story and scenario file the change adds or revises in the feature bundle has a whole-file entry
- Every app-local scenario file the change adds or changes is listed by path under `## App-local scenario files`, with its base text when the file existed before the change, matching the file as it will stand just before the promotion PR merges
- Every modified or removed unit records base text copied from the current feature spec
- Added and new text is in durable tense

A TRD is ready for User Stories when:
- Architecture diagram is clear and matches the file structure
- Public API signatures are defined
- Dependencies are listed
- Testing strategy covers the acceptance criteria

## Deltas

Draft the change's deltas once the PRD and TRD are approved, and present them for approval with the TRD or right after it. Write one delta per feature spec document the change touches, listing each spec unit it adds, modifies or removes. For a feature's first version, every unit is added. Consult `references/changes-and-deltas.md` for the format and `templates/documents/delta.md.tmpl` for the template.

## Evolution Strategy

A PRD and a TRD are the record of one change, not living documents. A change to requirements, stories or scenarios is drafted in `shaping/{feature}--{change}/` and ratified by a promotion PR, like a new feature. Only edits that don't change meaning (typos, links, clarifications) go directly into ratified documents. See `docs/METHODOLOGY.md` for full conventions.

- A later revision of the feature is a new change with its own PRD, TRD and deltas, not an edit to an earlier change's documents.
- PRDs and TRDs have no changelog section. The reason for each change is in the PRD, and the feature log (`references/feature-bundles.md`) records when it was ratified, shipped and canonized.
- A change that would replace most of a feature's spec units is a fundamental change ([Classifying the work](changes-and-deltas.md#classifying-the-work)).

## Templates

The PRD Structure and TRD Structure sections above are the templates: use their required sections, in order. Once the project has ratified features in `docs/product/features/`, follow their local conventions as well, but the required sections still apply.
