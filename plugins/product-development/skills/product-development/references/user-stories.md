# User Stories

## Inputs

- Approved PRD at `docs/product/shaping/{feature}/PRD.md` while the change is drafted
- TRD at `docs/product/shaping/{feature}/TRD.md` (for technical feasibility context)
- For a feature that already has ratified documents, also read the baseline in `docs/product/features/{feature}/`: its PRD, TRD and existing stories
- Approved, versioned product constitution at `docs/product/constitution.md`
- Approved, versioned product vision at `docs/product/vision.md`

## Output Location

Stories are drafted with their change in `shaping/` and move into `docs/product/features/{feature}/stories/` when the promotion PR merges.

```
docs/product/shaping/{feature}/stories/
├── US-001-<short-name>.md
├── US-002-<short-name>.md
└── ...
```

## Story Format

Each story is a separate markdown file. Stories are **living artifacts** that progress through a lifecycle (see `docs/METHODOLOGY.md`).

```markdown
# US-{NNN}: {Short title}

**Status:** Draft | Ready | In Progress | Done | Archived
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

Stories progress through statuses:

- **Draft** — story is being written, acceptance criteria may be incomplete
- **Ready** — story is approved and ready for scenario writing or implementation
- **In Progress** — story is being implemented
- **Done** — story is implemented, scenarios pass
- **Archived** — story has been superseded or is no longer relevant

Done and archived stories remain in `stories/` for traceability. If the directory becomes noisy, completed stories may be moved to `stories/archive/`.

## Quality Criteria

Stories are ready for BDD Scenarios when:
- Every PRD functional requirement is covered by at least one story
- Acceptance criteria are testable and specific
- Stories are small enough to implement individually
- Personas match those defined in the PRD
- Constitutional constraints and approved vision intent are preserved
