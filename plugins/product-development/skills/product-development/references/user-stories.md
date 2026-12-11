# User Stories

## Inputs

Start only once the change's PRD, TRD and deltas are approved. The same prerequisite holds for finishing stories already drafted: without it, go back to Requirements.

- Approved PRD at `docs/product/shaping/{feature}--{change}/PRD.md` while the change is drafted
- Approved TRD at `docs/product/shaping/{feature}--{change}/TRD.md` (for technical feasibility context)
- For an existing feature, also read its feature spec and the stories of shipped behavior in `docs/product/features/{feature}/stories/`
- Approved, versioned product constitution at `docs/product/constitution.md`
- Approved, versioned product vision at `docs/product/vision.md`

A writing sub-agent receives these inputs and this reference, and returns the story files written to disk.

## Output Location

Draft stories with their change, in `shaping/`. [Story Lifecycle](#story-lifecycle) says where they go when the promotion PR merges and when the change is canonized.

```
docs/product/shaping/{feature}--{change}/stories/
├── US-001-<short-name>.md
├── US-002-<short-name>.md
└── ...
```

## Story Format

Each story is a separate markdown file. Story numbers are unique within the feature, like spec-unit IDs: a new story takes the next free number.

```markdown
---
type: story
title: "US-{NNN}: {Short title}"
description: {One sentence: who wants what.}
status: draft
---

# US-{NNN}: {Short title}

**PRD Requirement:** FR-{N}, NFR-{N}

## Story

As a {persona},
I want {capability},
so that {benefit}.

## Acceptance Criteria

- [ ] {Criterion 1 — testable, specific}
- [ ] {Criterion 2}
- [ ] {Criterion 3}

## Notes

{Any context, constraints, or open questions not captured above.}
```

## Writing Conventions

### Personas

Take personas from the PRD. The PRD names the people the feature serves; reuse those names exactly so every story traces to a persona the PRD defines. If a story needs a persona the PRD does not name, stop and add it to the PRD first.

### Acceptance criteria

Each criterion must be:
- **Testable** — can be verified as true or false
- **Specific** — no ambiguity about what "done" means
- **Independent** — doesn't depend on other criteria being checked first

Write criteria in plain language, not Gherkin. Gherkin comes in BDD Scenarios.

**Good:** "An accepted invitation appears in the invitee's calendar"
**Bad:** "Invitations work correctly" (not testable — what does "correctly" mean?)

### Story sizing

Stories should be small enough to implement in a single focused session. If a story has more than 5-6 acceptance criteria, consider splitting it.

### Traceability

Every story references one or more PRD requirements by ID (FR-1, NFR-2, etc.). Every functional requirement in the PRD should be covered by at least one story.

Stories also preserve foundation alignment:

- Constitutional constraints from the PRD/TRD remain visible in acceptance criteria or notes.
- User intent, personas, and benefits stay aligned with the approved vision.
- If a story would weaken a constitutional principle or conflict with the approved vision, stop and resolve the foundation artifact before writing scenarios.

## Platform-Level Artifacts

User stories describe **user intent**, not surface-specific interactions. A story like "As an invitee, I want to accept a calendar invitation, so that the event appears in my calendar" applies to every surface. The surface-specific details (tapping a notification on a phone or clicking a link in a browser) are captured in BDD Scenarios.

If a story can only apply to one surface, note the surface in the story's metadata but keep the file at platform level. This makes it visible in cross-surface planning.

## Story Lifecycle

A story has no status field of its own. Its OKF `status` follows from its path, and its place follows its change's state:

- In `shaping/{feature}--{change}/stories/` while the change is Shaping or In review
- In `features/{feature}/changes/{change}/stories/` while the change is Ratified or Shipped
- In `features/{feature}/stories/` at the feature root, beside the stories of other shipped behavior, once the change is Canonized and the story has shipped

Canonization moves a story that shipped as ratified to the feature root. When the story changed, was rebased or shipped only in part, canonization writes the text from its reconciled delta entry there instead, and the change's own file stays in the archived change. A deferred story stays there too ([Reconciling at canonization](changes-and-deltas.md#reconciling-at-canonization)).

Every story file the change adds or revises is a whole-file unit with its own entry in the change's deltas: `ADDED` for a file new to the feature root, `MODIFIED` for a revised one, with the shipped file as base text. To revise a shipped story, a change carries the new version in its own `stories/` under the same name. To withdraw one, the change lists it as a removed whole-file unit. See `references/changes-and-deltas.md`.

## Quality Criteria

Stories are ready for BDD Scenarios when:
- Every PRD functional requirement is covered by at least one story
- Acceptance criteria are testable and specific
- Stories are small enough to implement individually
- Personas match those defined in the PRD
- Constitutional constraints and approved vision intent are preserved
