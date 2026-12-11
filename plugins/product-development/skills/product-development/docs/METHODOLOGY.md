# Specification Evolution Methodology

Product documents evolve with the product, at different rates and in different ways. This document gives the evolution strategy for each kind. It is an overview: the references it links own the detailed rules.

## Core Principle

**Traceability over format.** It must be possible to trace any current specification back to the decision that created it, whether the specification is updated in place or superseded by a new document. Git history and the change archive provide this for feature specs and changes. Explicit supersession headers provide it for immutable documents.

## Stages Carry Authority

A product document's authority comes from the stage directory it sits in, not from a status field. A status field drifts once code ships unless someone remembers to update it; a path moves in the same pull request as the work. ADR 0001 (stage directories carry authority) records the decision.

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
- A spike's code never admits a spec either. Its decision ledger lives with the spike, never in `docs/product/`, and its entries move into lasting documents when the spike ends ([idea-discovery-and-spikes.md](../references/idea-discovery-and-spikes.md#decision-ledger)).

The evolution strategies below apply once a document has the authority of its stage: foundation documents once approved, changes once ratified into `features/`, and feature specs always. Ideas and shaping documents are drafts and change freely.

## The Change Model

A feature lives in its own feature bundle, `docs/product/features/{feature}/`, inside the product's OKF bundle at `docs/product/`. The bundle separates what the feature does now from the changes that got it there. ADR 0002 (deltas with base text, canonized at ship) and ADR 0003 (product documents form one OKF bundle) record the decisions.

- The **feature spec**, a feature overview plus facet specs, describes shipped behavior only, in durable tense ([feature-bundles.md](../references/feature-bundles.md#feature-spec)).
- A **change** is one bounded addition to or revision of a feature, including its first version. Every PRD and TRD describes a change ([changes-and-deltas.md](../references/changes-and-deltas.md)).
- A change's **deltas** list the spec units it adds, modifies or removes. Each modified or removed unit records its base text.
- A **spec unit** is an independently changeable section of the feature spec with a stable ID, such as `FR-12` invitation expiry or `MEM-02` membership status transitions, or a whole platform-level scenario file. A story file that a change adds or revises is handled the same way.
- **Canonization** makes a shipped change part of the feature spec ([canonization.md](../references/canonization.md)).
- The **feature log** records each feature's dated history and reasons. The **lineage log** records feature splits, merges and drops, dropped changes, and promotion PRs closed without merging.

### Lifecycle of a change

1. **Shaping.** The change is drafted in `shaping/{feature}--{change}/`. Its shaping document and PRD record why it is being made and on what evidence ([provenance](../references/changes-and-deltas.md#provenance)). A change to an existing feature names it with `x-amends: {feature}`, and the ratified feature spec stays in force while the change is worked out.
2. **Ratification.** After the overlap check, the maintainer merges the promotion PR. The change moves to `features/{feature}/changes/{change}/`.
3. **Implementation.** The handoff gives the ratified change to the implementation workflow, `delivery-engineering` or the project's own. This skill writes no implementation plan.
4. **Shipped.** Each project names its ship signal, the event that makes a change live. When it fires, a Shipped entry in the feature log records the evidence, so the state survives a restart. The change stays in `changes/{change}/`.
5. **Canonization.** The agent accounts for each requirement and scenario as shipped, changed or deferred, and the maintainer approves any change in meaning. After the base check, the canonization PR:
   - applies the deltas, reconciled with that accounting, to the feature spec;
   - moves or writes to the feature root the story and platform-level scenario files that the reconciled deltas list, so deferred ones never reach it;
   - archives the change to `changes/archive/YYYY-MM-DD-{change}/`, with the ratified deltas' content intact and its documents' `status` set to `deprecated`;
   - records the outcome in the feature log, and starts a shaping item for each deferred requirement.

App-local scenario files stay with their app throughout. The promotion PR edits them in place, and the deltas account for them [separately](../references/changes-and-deltas.md#app-local-scenario-files).

A change withdrawn before it ships is Dropped: its directory is deleted and the lineage log records why.

### Execution plans stay out of Git

An execution plan describes how one piece of work gets done and goes stale once it merges. It is not a product document, has no OKF type and stays out of Git. `delivery-engineering` uses the PR body as the plan. What outlives the work has a home of its own:

| Content | Home |
|---------|------|
| Change-scoped design | The change's TRD |
| Ship order and conditions | The product's delivery plan |
| Decisions | An ADR or the feature log |
| Product questions | The open-questions register |

### Parallel changes

Two changes to one feature can be in flight together. Two checks keep the second from silently overwriting the first:

- The [overlap check](../references/changes-and-deltas.md#overlap-check), when a promotion PR is prepared and again just before it merges, finds other in-flight changes that touch the same spec units or add a unit with the same ID. The maintainer orders or combines them.
- The [base check](../references/changes-and-deltas.md#base-check), at canonization and again just before the canonization PR merges, compares each recorded base text with the latest feature spec. If the spec has drifted, the delta is rebased first, and the maintainer confirms any change in meaning.

`changes-and-deltas.md` walks through [two parallel changes](../references/changes-and-deltas.md#worked-example-two-parallel-changes), and the skill's test fixture runs them.

## Evolution Strategies

### Immutable + Supersede

The document is never modified after approval. When the specification must change, a new version supersedes it.

**Mechanism:** Each approved version has an immutable copy, in `docs/product/constitutions/` or `docs/product/visions/`. `constitution.md` and `vision.md` hold the latest approved version. The new version's `Supersedes:` line names the version it replaces; nobody edits the old copy to point forward. Both remain in the repository for historical reference. The version rules are in [product-constitution.md](../references/product-constitution.md#versioning-and-approval) and [product-vision.md](../references/product-vision.md#versioning-and-approval).

```markdown
Version: 2.0.0
Supersedes: [visions/vision-v1.0.0.md](visions/vision-v1.0.0.md)
```

**Use for:** Governance documents, where changes are rare, consequential and need deliberate review. A quiet edit to the constitution undermines its authority.

### Change Record

A change's PRD, TRD, deltas, stories and scenarios are the dated record of one bounded change. They are written before the change ships, so planning tense is correct in the PRD and TRD. They are not re-tensed after it ships: in the change archive, the same text reads as history.

**Mechanism:** Draft in `shaping/{feature}--{change}/`, ratify by a promotion PR, canonize at ship, archive. A later revision of the feature is a new change, not an edit to an earlier one.

**Use for:** PRDs, TRDs, deltas, and the stories and scenarios a change adds or revises.

### Current State, Canonized at Ship

The document describes what the product does now, in durable tense. Its meaning changes only when a shipped change is canonized into it.

**Mechanism:** Canonization applies a change's deltas unit by unit, after the base check. Change events go in the feature log, never in the document. Edits that don't change meaning (typos, links, clarifications) may go in directly.

**Use for:** The feature spec, and the stories and scenarios at the feature root.

### Living + Self-Verifying

The specification is tied to automated tests. When behavior changes, the specification is updated, and the test suite validates that it matches reality. Stale specs fail the build.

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
| Open questions | Removed when answered; index generated | Each document's Open Questions table; product-wide ones in `docs/product/open-questions.md` | The answer has [one home](../references/open-questions.md#when-a-question-is-answered), outside the table |
| Feature log, lineage log | Append-only | `features/{feature}/log.md`, `features/log.md` | History and reasons |

## Feature Log Conventions

The feature log replaces the changelog tables that PRDs and TRDs used to end with. Change events ("replaces X", "added Y") go there, never in spec prose. [feature-bundles.md](../references/feature-bundles.md#feature-log) owns its events, entry format and links, and those of the [lineage log](../references/feature-bundles.md#lineage-log). These conventions apply as well:

- The reason matters more than the description. Git diff shows *what* changed, but not *why*.
- Consequential decisions also get an ADR, linked from the entry.
- Minor corrections (typos, formatting) do not need entries.

## Classifying a Change

A change to requirements, stories or scenarios is drafted in `shaping/{feature}--{change}/` and ratified by a promotion PR, like a new feature. Only edits that don't change meaning (typos, links, clarifications) go directly into ratified documents.

When discovery finds that proposed work may touch an existing feature, classify it before shaping, as [changes-and-deltas.md](../references/changes-and-deltas.md#classifying-the-work) describes. Discovery is not approval: nothing changes the feature spec until a change is ratified and ships.

Constitution and vision changes follow Immutable + Supersede instead.
