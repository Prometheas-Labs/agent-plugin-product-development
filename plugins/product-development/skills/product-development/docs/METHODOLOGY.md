# Specification Evolution Methodology

Product specifications are living artifacts that evolve alongside the product. Different artifact types evolve at different rates and in different ways. This document defines the evolution strategy for each artifact in the product development lifecycle.

## Core Principle

**Traceability over format.** Whether a specification is updated in place or superseded by a new document, the requirement is that any current specification can be traced back to the decision that created it. Git history and the change archive provide this for feature specs and changes. Explicit supersession headers provide this for immutable documents.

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

The evolution strategies below apply once a document has the authority of its stage: foundation documents once approved, changes once ratified into `features/`, and feature specs always. Ideas and shaping documents are drafts and change freely.

## The Change Model

A feature lives in its own feature bundle, `docs/product/features/{feature}/`, inside the product's OKF bundle at `docs/product/`. The bundle separates what the feature does now from the changes that got it there. ADR 0002 (deltas with base text, canonized at ship) and ADR 0003 (product documents form one OKF bundle) record the decisions. `references/feature-bundles.md` and `references/changes-and-deltas.md` hold the details.

- The **feature spec**, a feature overview plus facet specs, describes shipped behavior only, in durable tense.
- A **change** is one bounded addition to or revision of a feature, including its first version. Every PRD and TRD describes a change. Its **deltas** list the spec units it adds, modifies or removes; each modified or removed unit records its base text.
- A **spec unit** is an independently changeable section of the feature spec with a stable ID, such as `FR-12` invitation expiry or `MEM-02` membership status transitions, or a whole scenario file.
- **Canonization** makes a shipped change part of the feature spec: it accounts for each requirement and scenario as shipped, changed or deferred, applies the deltas as reconciled with that accounting, moves the story and scenario files the reconciled deltas list to the feature root, archives the change, and logs the outcome. Every story and scenario file a change adds or revises is a whole-file unit in its deltas, so a deferred one never reaches the feature root.
- The **feature log** records each feature's dated history and reasons. The **lineage log** records feature splits, merges and drops, dropped changes, and promotion PRs closed without merging.

### Lifecycle of a change

1. **Shaping.** The change is drafted in `shaping/{feature}--{change}/`. The shaping document and the PRD hold the change's provenance: affected consumers, compatibility constraints, who decided what and when, evidence with the claim each source supports, rejected alternatives, and non-goals and boundaries for the delivery team (`references/changes-and-deltas.md`, Provenance). A change to an existing feature names it with `x-amends: {feature}`; the ratified feature spec stays in force while the change is worked out.
2. **Ratification.** The maintainer merges the promotion PR, after the overlap check. The change moves to `features/{feature}/changes/{change}/`. The merge is the approval record.
3. **Implementation and Shipped.** The handoff gives the ratified change to the implementation workflow, `delivery-engineering` or the project's own; this skill writes no implementation plan. Each project names its ship signal, the event that makes a change live. When it fires, a Shipped entry in the feature log records the evidence, so the state survives a restart. The change stays in `changes/{change}/`.
4. **Canonization.** After the base check, the deltas are applied to the feature spec, the story and scenario files the reconciled deltas list move to the feature root, the change moves to `changes/archive/YYYY-MM-DD-{change}/` with its ratified deltas' content intact and its documents' `status` set to `deprecated`, and a feature-log entry records the outcome. Deferred requirements become shaping items. The change is now Canonized. `references/canonization.md` holds the workflow step by step: a coverage check that accounts for each requirement and scenario as shipped, changed or deferred, with the maintainer's approval for any change in meaning; the base check; applying the reconciled deltas; archiving the change; and the Canonized log entry.

A change withdrawn before it ships is Dropped: its directory is deleted and the lineage log records why.

### Execution plans stay out of Git

Execution plans stay out of Git. They describe how one piece of work gets done and go stale once it merges, so they are not product documents and have no OKF type. `delivery-engineering` uses the PR body as the plan. What outlives the work has a home of its own: change-scoped design in the change's TRD, ship order and conditions in the product's delivery plan, decisions in an ADR or the feature log, and product questions in the open-questions register.

### Parallel changes

Two changes to one feature can be in flight together. Two checks keep the second from silently overwriting the first:

- The **overlap check**, when a promotion PR is prepared and again just before it merges, finds other in-flight changes that touch the same spec units or add a unit with the same ID. The maintainer orders or combines them.
- The **base check**, at canonization and again just before the canonization PR merges, compares each recorded base text with the latest feature spec. If the spec has drifted, the delta is rebased first, and the maintainer confirms any change in meaning.

`references/changes-and-deltas.md` walks through two parallel changes, and the skill's test fixture runs them.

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

### Change Record

A change's PRD, TRD, deltas, stories and scenarios are the dated record of one bounded change. They are written before the change ships, so planning tense is correct in the PRD and TRD. They are not re-tensed after it ships: canonization moves the change to the change archive, where the same text reads as history.

**Mechanism:** Draft in `shaping/{feature}--{change}/`, ratify by a promotion PR, canonize at ship, archive. A later revision of the feature is a new change, not an edit to an earlier one.

**Use for:** PRDs, TRDs, deltas, and the stories and scenarios a change adds or revises.

### Current State, Canonized at Ship

The document describes what the product does now, in durable tense, and changes only when a shipped change is canonized into it.

**Mechanism:** Canonization applies a change's deltas unit by unit, after the base check. Change events go in the feature log, never in the document. Edits that don't change meaning (typos, links, clarifications) may go in directly.

**Use for:** The feature spec, and the stories and scenarios at the feature root.

### Living + Self-Verifying

The specification is tied to automated tests. When behavior changes, the specification is updated, and the test suite validates that the specification matches reality. Stale specs fail the build.

**Mechanism:** Gherkin `.feature` files are executable. Step definitions run as tests. A failing scenario means the specification and the implementation have diverged.

**Use for:** Behavioral contracts expressed as BDD scenarios. These are the only artifacts that can be mechanically verified for staleness.

## Strategy by Artifact Type

| Artifact | Strategy | Location | Rationale |
|----------|----------|----------|-----------|
| Constitution | Immutable + supersede (semver) | `docs/product/` | Governance changes are rare and consequential |
| Vision | Immutable + supersede (semver) | `docs/product/` | Strategic direction changes are deliberate |
| Vision companion documents | Current state, maintainer-approved | `docs/product/vision-{topic}.md` | Change more often than the core; must agree with it |
| Research notes | Dated, superseded by a newer note | `docs/product/research/` | Evidence is a record of what was known when |
| Idea | Draft | `docs/product/ideas/` | No requirements authority; moves to `shaping/` when shaping starts |
| Shaping document | Draft | `docs/product/shaping/{feature}--{change}/` | Tentative design; moves with its change on promotion, or is absorbed into the PRD |
| PRD, TRD, deltas | Change record | `shaping/{feature}--{change}/`, then `features/{feature}/changes/{change}/`, then `changes/archive/` | One change, written before it ships |
| Feature spec | Current state, canonized at ship | `docs/product/features/{feature}/` | Shipped behavior only |
| User Stories | Change record, then current state | The change's `stories/`, then the feature root's `stories/` at canonization | Unshipped stories never sit beside shipped ones |
| Platform Scenarios | Living + self-verifying | The change's `scenarios/`, then the feature root's `scenarios/` at canonization | Executable behavioral contracts |
| Surface Scenarios | Living + self-verifying | `apps/{surface}/docs/features/{feature}/scenarios/` | Surface-specific executable contracts |
| Open questions | Removed when answered; index generated | Each document's Open Questions table; product-wide ones in `docs/product/open-questions.md` | The answer moves into the spec, an ADR or the feature log, so it has one home |
| Feature log, lineage log | Append-only | `features/{feature}/log.md`, `features/log.md` | History and reasons |

## Feature Log Conventions

The feature log replaces the changelog tables PRDs and TRDs used to end with. Each feature's `log.md` holds dated entries, oldest first, for each change's ratification, ship signal and canonization, and for decisions no change record holds. Entries follow the log format in [feature-bundles.md](../references/feature-bundles.md#feature-log): a `## YYYY-MM-DD` date heading, then one list item for each event, with its details nested inside it.

- Record the date, the change, the reason and links
- Link records that outlive canonization: the promotion PR for Ratified, the ship evidence for Shipped, the archive path for Canonized. `changes/{change}/` is deleted when the change is archived
- The reason matters more than the description: git diff shows *what* changed, but not *why*
- Change events ("replaces X", "added Y") go here, never in spec prose
- Consequential decisions also get an ADR, linked from the entry
- Minor corrections (typos, formatting) do not need entries

The lineage log, `features/log.md`, records events that span features: splits, merges and drops, dropped changes, and promotion PRs closed without merging. A bundle or change that is removed is deleted, not left as a stub; its lineage entry links the last commit that had it.

## Classifying a Change

A change to requirements, stories or scenarios is drafted in `shaping/{feature}--{change}/` and ratified by a promotion PR, like a new feature. Only edits that don't change meaning (typos, links, clarifications) go directly into ratified documents.

When discovery finds that proposed work may touch an existing feature, classify it before shaping:

| Classification | Path |
|----------------|------|
| Independent new feature | A change in `shaping/` that creates a new feature bundle when ratified |
| Incremental amendment | A small change, with deltas against the existing feature spec |
| Evolution or migration | A change in `shaping/` that names its target feature with `x-amends: {feature}`. The ratified feature spec stays in force while the change is worked out. |
| Fundamental change | A change whose deltas replace most spec units, or a lineage event (split, merge or drop) recorded in the lineage log |

Work on an existing feature is a change to that feature's bundle, so the feature keeps one lineage. Discovery is not approval: nothing changes the feature spec until a change is ratified and ships.

A fundamental change is the right path when:
- Replacing the underlying technology (e.g., migrating from PostHog to another vendor)
- Fundamentally changing the privacy or consent model
- Rearchitecting a feature to the point where most of its spec units would be rewritten
- Splitting one feature into several, or merging several into one

The threshold is judgment-based: if someone reading the deltas would be confused by the volume of changes relative to the feature's current spec, treat it as a fundamental change and say so in the PRD.

Constitution and vision changes follow Immutable + Supersede instead.
