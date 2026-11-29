# Product Development

How a product's intent is written down, approved, changed and kept true as the product evolves, from foundation documents through feature specs.

## Language

### Foundation

**Foundation documents**:
The approved, versioned constitution and vision that every feature must align with.
_Avoid_: Anchor docs

**Foundation Gate**:
The check that approved, versioned foundation documents exist before a PRD is drafted.
_Avoid_: Foundation Stage

**Alignment check**:
A PRD's assessment against the constitution's principles and the approved vision.

**Amendment**:
A versioned change to a foundation document.

### Stages and early work

**Stage**:
A category of authority for product documents, shown by the directory a document sits in: `ideas/`, `shaping/` or `features/`.
_Avoid_: Phase, maturity

**Idea**:
An early sketch that nobody is shaping yet. It has no requirements authority.
_Avoid_: Seedling, backlog item

**Idea discovery**:
A scoped subagent search of ideas for any that bear on an upcoming design or plan.

**Shaping document**:
The tentative design of a change while it is worked out. ADRs and contracts it links keep their own authority.
_Avoid_: Shaping spec, draft spec

**Spike**:
A disposable prototype that answers a shaping question. Its code never admits a spec.

**Decision ledger**:
An append-only record of the decisions an agent makes during an unattended spike, kept for the maintainer's review. When the spike ends, every entry is absorbed into a lasting document before the ledger is deleted.

**Open question**:
An unchecked assumption or an undecided choice, recorded in the one document it concerns, together with what it blocks and how it will be resolved.
_Avoid_: TBD, unknown

**Blocking level**:
What an open question holds back: `design` (ratification), `implementation` (handoff), `release` (shipping or a delivery-plan step) or `none yet`.

**Delivery plan**:
The product's intended order of what ships, with the conditions each step must meet. It holds no tasks or owners.
_Avoid_: Implementation plan, release plan

### Features

**Feature**:
A product capability with a stable ID.
_Avoid_: Direction, epic

**Feature bundle**:
The directory, inside the product's OKF bundle at `docs/product/`, that holds everything about one feature: its spec, changes, stories, scenarios and log.
_Avoid_: Feature folder

**Feature spec**:
The current-state documents of a feature bundle, describing the feature's shipped behavior.
_Avoid_: Living spec, PRD

**Feature overview**:
The document that opens a feature spec, summarizes the feature and links to its facet specs. Until the feature's first change is canonized, it is metadata-only: front matter, title and History, with no behavior claims, even after that change has shipped.
_Avoid_: Entry document, main spec

**Facet spec**:
A current-state document that covers one face of a feature, such as one user type, workflow or contract.
_Avoid_: Seam document, spec fragment, spec slice

**Spec unit**:
An independently changeable section of a feature spec with its own stable ID. Examples: `FR-12` invitation expiry, `NFR-03` invite acceptance latency, `MEM-02` membership status transitions, and a whole scenario file such as `accept-invitation.feature`.
_Avoid_: Requirement block

**Feature tag**:
A code comment that names the feature a file or declaration implements, by stable ID.

**Feature path convention**:
Placing files that cannot carry comments under a path segment named for their feature's ID.

### Changes

**Change**:
A bounded addition to or revision of a feature, including its first version, described by a PRD, a TRD and deltas.
_Avoid_: Amendment, change proposal, evolution

**Change state**:
A change's position in its lifecycle: Idea, Shaping, In review, Ratified, Shipped, Canonized or Dropped.
_Avoid_: Status (that is OKF's readiness field)

**Ratification**:
The maintainer's approval of a change, recorded by merging its promotion PR.
_Avoid_: Sign-off

**Promotion PR**:
The pull request whose merge ratifies a change and admits it to its feature bundle.

**Delta**:
An explicit set of spec units that a change adds, modifies or removes.
_Avoid_: Patch, diff

**Base text**:
The content of a spec unit recorded when a delta modifies or removes it.

**Overlap check**:
A check that finds concurrent changes targeting the same spec units, so the maintainer can sequence or combine them.

**Base check**:
A check that finds drift between a delta's base text and the current feature spec, so the delta can be rebased before canonization.

**Shipped**:
The change state reached when a change meets the project's definition of live. The change still sits in `changes/<change>/`; the project's ship signal, not the path, marks this state. It triggers canonization.
_Avoid_: Reconciled, delivered, implemented

**Ship signal**:
The event a project names as making a change live, such as the implementation PR merging, a release, or a feature flag reaching everyone. It marks a change Shipped and triggers canonization.
_Avoid_: Release, launch, go-live (each project's word for the event varies; this names its role)

**Canonization**:
Making a shipped change part of the feature spec: accounting for each requirement and scenario as shipped, changed or deferred, applying its deltas, archiving the change and logging the outcome.
_Avoid_: Fold, reconcile, assimilate, apply

**Canonized**:
The change state of a change whose deltas are in the feature spec. The change sits in the change archive.

**Dropped**:
The change state of a change withdrawn before it shipped, removed and logged in the lineage log with a reason.

**Change archive**:
The record of a feature's canonized changes, kept as history.

### Logs

**Feature log**:
One feature's dated history and the reasons behind each change.
_Avoid_: Changelog, history section

**Lineage log**:
The product-wide record of feature splits, merges and drops, dropped changes, and promotion PRs closed without merging, with reasons.

### Delivery boundary

**Handoff**:
What a ratified change gives the implementation workflow: the change, its stories and scenarios, the affected feature spec, the foundation documents, the project's ship signal and any open release-level questions. It is drafted at ratification and sent once no implementation-level question remains open.

### Adoption

**Modernization**:
Converting specs written with an earlier version of this skill into feature bundles, separating shipped behavior, approved unbuilt work and drafts.
_Avoid_: Migration, upgrade

**Retrofit**:
Discovering a codebase's features from the maintainer's account and repo evidence, then seeding ideas and shaping documents.
_Avoid_: Onboarding, backfill

**Feature inventory**:
The maintainer-approved list of features a retrofit produces, routing each one to modernization, shaping or ideas. It is discarded once its features are seeded.
_Avoid_: Feature map

**Feature lens**:
One strategy for finding feature evidence in a codebase, such as the domain model, screens and flows, or commit history.
_Avoid_: Survey angle

**Artifact retirement**:
Removing a legacy spec artifact, with the maintainer's approval, once its durable content lives elsewhere: in a feature spec for specs of shipped behavior, or in a shaping document, ADR or log for plans and design docs.
