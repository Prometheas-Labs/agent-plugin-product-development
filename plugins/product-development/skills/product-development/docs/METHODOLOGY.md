# Specification Evolution Methodology

Product specifications are living artifacts that evolve alongside the product. Different artifact types evolve at different rates and in different ways. This document defines the evolution strategy for each artifact in the product development lifecycle.

## Core Principle

**Traceability over format.** Whether a specification is updated in place or superseded by a new document, the requirement is that any current specification can be traced back to the decision that created it. Git history provides this for living documents. Explicit supersession headers provide this for immutable documents.

## Stages Carry Authority

A product document's authority comes from the stage directory it sits in, not from a status field. A status field drifts once code ships unless someone remembers to update it; a path moves in the same pull request as the work. The decision is recorded in ADR 0001 (stage directories carry authority).

| Stage | Holds | Authority |
|-------|-------|-----------|
| `docs/product/ideas/` | Early sketches nobody is shaping yet | None. Agents read an idea only when the task names it, or through idea discovery. |
| `docs/product/shaping/` | Changes being worked out: shaping documents and draft PRDs, TRDs, stories and scenarios | Tentative context for work on that feature. ADRs and contracts that a shaping document links keep their own authority. |
| `docs/product/features/` | Ratified changes and shipped feature specs | Requirements |

### Promotion rule

- The maintainer moves an idea to `shaping/` when they start shaping it.
- The Foundation Gate blocks drafting a PRD, not ideas or shaping.
- A PRD is drafted in `shaping/`. Merging the change's promotion PR ratifies the change and moves it into `features/`. The merge is the approval record.
- Code alone never admits a spec to `features/`. Behavior found only in code enters through `ideas/` or `shaping/` and is promoted like any other change.
- A spike's code never admits a spec either. Its decision ledger lives with the spike, never in `docs/product/`, and its entries move into lasting documents when the spike ends.

The evolution strategies below apply once a document has the authority of its stage: foundation documents once approved, PRDs, TRDs, stories and scenarios once ratified into `features/`. Ideas and shaping documents are drafts and change freely.

## Evolution Strategies

### Immutable + Supersede

The document is never modified after approval. When the specification must change, a new version is created. The old version is marked as superseded.

**Mechanism:** The new document includes a header indicating what it supersedes. The old document receives a header indicating what supersedes it. Both remain in the repository for historical reference.

```markdown
**Supersedes:** constitution-v1.0.0.md
```

```markdown
**Superseded by:** constitution-v2.0.0.md
**Status:** Archived
```

**Use for:** Governance documents where changes are rare, consequential, and require deliberate review. A quiet edit to the constitution undermines its authority.

### Living Document

The document keeps one current version. A changelog section at the bottom records significant changes with date, description, and rationale.

**Mechanism:** Once the document is ratified, a change to its meaning is drafted in `shaping/{feature}/` and ratified by a promotion PR (see [When to Supersede vs. Update](#when-to-supersede-vs-update)). Append to the changelog. Git history provides the full diff.

```markdown
## Changelog

| Date | Change | Rationale |
|------|--------|-----------|
| 2026-03-15 | Added accepting a recurring series in one step | Invitees declined weekly events rather than accept each occurrence |
| 2026-03-01 | Initial version | — |
```

**Use for:** Specifications that evolve incrementally. Adding a new analytics event, refining acceptance criteria, updating a dependency version.

**When to supersede instead:** If the changes are so extensive that the document is no longer recognizable from its original form — a major pivot, a complete rearchitecture, or a fundamental change in approach — create a new document and supersede the old one rather than editing it beyond recognition.

### Living + Self-Verifying

The specification is tied to automated tests. When behavior changes, the specification is updated, and the test suite validates that the specification matches reality. Stale specs fail the build.

**Mechanism:** Gherkin `.feature` files are executable. Step definitions run as tests. A failing scenario means the specification and the implementation have diverged.

**Use for:** Behavioral contracts expressed as BDD scenarios. These are the only artifacts that can be mechanically verified for staleness.

## Strategy by Artifact Type

| Artifact | Strategy | Location | Rationale |
|----------|----------|----------|-----------|
| Constitution | Immutable + supersede (semver) | `docs/product/` | Governance changes are rare and consequential |
| Vision | Immutable + supersede (semver) | `docs/product/` | Strategic direction changes are deliberate |
| Idea | Draft, no changelog | `docs/product/ideas/` | No requirements authority; moves to `shaping/` when shaping starts |
| Shaping document | Draft, no changelog | `docs/product/shaping/{feature}/` | Tentative design; moves with its change on promotion |
| PRD | Living document with changelog | `docs/product/shaping/{feature}/` while shaped, `docs/product/features/{feature}/` once ratified | Requirements evolve incrementally |
| TRD | Living document with changelog | `docs/product/shaping/{feature}/` while shaped, `docs/product/features/{feature}/` once ratified | Architecture tracks requirements |
| User Stories | Living — add, complete, archive | `stories/` under the change's stage directory | Stories are transient work items |
| Platform Scenarios | Living + self-verifying | `scenarios/` under the change's stage directory | Executable behavioral contracts |
| Surface Scenarios | Living + self-verifying | `apps/{surface}/docs/features/{feature}/scenarios/` | Surface-specific executable contracts |

## User Story Lifecycle

Stories have a status field that tracks their progress:

- **Draft** — story is being written, acceptance criteria may be incomplete
- **Ready** — story is approved and ready for scenario writing or implementation
- **In Progress** — story is being implemented
- **Done** — story is implemented, scenarios pass
- **Archived** — story has been superseded or is no longer relevant

Done and archived stories remain in the `stories/` directory for traceability. If the directory becomes noisy, completed stories may be moved to `stories/archive/`.

## Changelog Conventions

For living documents (PRDs, TRDs), the changelog section is the last section in the document.

- Record the date, a brief description of the change, and the rationale
- The rationale matters more than the description — git diff shows *what* changed, but not *why*
- The initial version entry has no rationale (it's self-evident)
- Minor corrections (typos, formatting) do not need changelog entries
- Changes to requirements, architecture, or acceptance criteria always get entries

## When to Supersede vs. Update

A change to requirements, stories or scenarios is drafted in `shaping/{feature}/` and ratified by a promotion PR, like a new feature. Only edits that don't change meaning (typos, links, clarifications) go directly into ratified documents.

The feature-evolution pathway (issue #23) will replace these strategies with a full change model. Until then, promotion's collision rule holds: if an amended document would replace a ratified one with the same name, the promotion stops and the maintainer decides.

Amend through shaping and promotion when:
- Adding a new requirement or event to an existing feature
- Refining acceptance criteria based on implementation learnings
- Updating dependency versions or technical details
- Correcting errors discovered during implementation

Supersede with a new document when:
- Replacing the underlying technology (e.g., migrating from PostHog to another vendor)
- Fundamentally changing the privacy or consent model
- Rearchitecting a feature to the point where the original PRD/TRD is unrecognizable
- Changing governance principles (constitution, vision)

The threshold is judgment-based: if someone reading the document would be confused by the volume of changes relative to the original intent, it's time for a new version.
