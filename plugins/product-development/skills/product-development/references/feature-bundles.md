# Feature Bundles

Load this reference when you create, read or change anything under `docs/product/features/`: a feature spec, a change waiting to ship, the feature log or the lineage log. How changes are drafted, checked and canonized is in [changes-and-deltas.md](changes-and-deltas.md). Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

## The product bundle

`docs/product/` is one Open Knowledge Format (OKF) v0.3 bundle. `docs/product/index.md` is the bundle root and declares `okf_version: "0.3"`. Every directory has a generated `index.md`; below the root these are plain listings without front matter. `index.md` and `log.md` are reserved names at every level, and neither carries front matter below the root. ADR 0003 (product documents form one OKF bundle) records the decision. The skill's OKF profile, [okf-profile.md](okf-profile.md), covers front matter, the generated indexes and the profile checks.

Every product document carries front matter with `type`, `title`, `description` and `status`, and may carry `tags`. `README.md` and `AGENTS.md` have no `type`, so they are not OKF concepts and keep their roles. `.feature` files are assets.

`type` comes from a closed list: `constitution`, `vision`, `research-note`, `idea`, `shaping`, `feature-spec-overview`, `feature-spec-facet`, `prd`, `trd`, `delta`, `story`, `delivery-plan`, `open-questions`. What a facet spec covers goes in open `tags`, for example `workflow`, `contract`, `policy`, `data`, `integration`, `permissions`, `entitlement`, `notification`, `screen`, `quality` or `user-type`.

`status` follows from the path. The path is the authority (ADR 0001, stage directories carry authority); `status` mirrors it for OKF consumers, and the two must agree.

| Path | OKF `status` |
|------|--------------|
| `ideas/`, `shaping/` | `draft` |
| `features/{feature}/changes/{change}/` (ratified or shipped change) | `stable` |
| Feature spec, and stories at the feature root | `stable` |
| `features/{feature}/changes/archive/` | `deprecated` |

Moving a document between these paths changes its `status` in the same pull request.

## Feature bundle layout

Each feature has one feature bundle, named for the feature's ID in lowercase kebab-case:

```
docs/product/features/
  index.md                       OKF listing, generated
  log.md                         lineage log: splits, merges, drops, dropped changes, closed promotion PRs
  {feature}/
    index.md                     OKF listing, generated
    log.md                       feature log: dated history and reasons
    {feature}-spec.md            feature overview
    {facet}.md                   facet specs: one user type, workflow or contract each
    stories/                     stories for shipped behavior
    scenarios/*.feature          scenarios for shipped behavior
    changes/{change}/            a ratified change waiting to ship, or shipped and waiting for canonization
      PRD.md
      TRD.md
      deltas/{facet}.delta.md
      stories/                   stories the change adds or revises
      scenarios/*.feature        scenarios the change adds or revises
    changes/archive/YYYY-MM-DD-{change}/
                                 a canonized change, kept as history
```

The feature root holds shipped behavior only. Everything about a change that has not been canonized stays in its `changes/{change}/` directory, including its stories and scenarios, so an expectation that hasn't shipped never sits beside shipped ones.

A feature bundle exists from the day its first change is ratified. Until that change is canonized, the bundle holds a metadata-only feature overview, the log and the change, and no facet specs. That holds while the change is Ratified and after it ships: behavior reaches the feature spec only through canonization, so between the ship signal and canonization a shipped first version is read from its change directory and its Shipped log entry.

- **At ratification**, the promotion PR writes a metadata-only feature overview: front matter with `type: feature-spec-overview`, a `title`, a `description` that names the feature's subject without claiming any behavior, and the `status` the path mapping gives the feature spec, `stable`; then the title and the History section. It has no summary, no facet table and no links to facets, stories or scenarios, which don't exist yet.
- **At the first canonization**, canonization writes the complete shipped overview and each new facet spec from the reconciled deltas. A delta that writes a facet spec opens with a `## DOCUMENT` entry holding the facet's front matter, title and summary, and its added units follow. The overview's delta rewrites the metadata-only overview with the complete one: its summary, a Facets row linking each facet with its spec-unit prefixes, and the stories and scenarios links. When part of the first version is deferred, the `DOCUMENT` text is reconciled too, so the overview and facet summaries describe only what shipped and link nothing deferred. See [changes-and-deltas.md](changes-and-deltas.md#deferred-stories-and-scenarios).

A later change that adds a facet does the same: its facet delta writes the facet, and its overview delta adds the facet's row.

## Feature spec

The feature spec is the feature overview plus its facet specs. It describes the feature's shipped behavior and nothing else.

- **Feature overview**, `{feature}-spec.md`, type `feature-spec-overview`. It summarizes what the feature is for, lists its facet specs with the spec-unit prefixes each one uses, and holds the feature's metadata in its front matter. Template: `templates/documents/feature-spec-overview.md.tmpl`.
- **Facet spec**, `{facet}.md`, type `feature-spec-facet`. It covers one face of the feature, such as one user type, one workflow or one contract. Its subject goes in `tags`. Template: `templates/documents/feature-spec-facet.md.tmpl`.

### Durable tense

Write the feature spec so that it stays true for as long as the behavior it describes:

- Present tense, describing what the feature does. "An invitation expires 14 days after it was sent", not "Invitations will expire".
- No change events. Words like "now", "no longer", "replaces", "new" or "formerly" describe a change; put the change in the feature log.
- No plans. No file lists, no dependencies to add or remove, no "to be built", no conditions on a future approval. A dependency or footprint map, where a project wants one, belongs in engineering documentation outside `docs/product/`.

Only canonization changes the meaning of a feature spec. Edits that don't change meaning (typos, links, clarifications) may go in directly.

### Spec units

A spec unit is an independently changeable section of a feature spec with a stable ID. Deltas add, modify and remove whole units, so the unit is the smallest thing two changes can collide on.

- A unit is a heading whose text starts with the unit's ID, then a space and a short name: `### FR-12 Invitation expiry`. The unit runs to the next heading at the same level or higher. Headings inside a unit sit at a deeper level. A heading inside a fenced code block is text: it neither starts nor ends a unit, and a `Section:` anchor never names it.
- An ID is an uppercase prefix, a hyphen and a number: `FR-12`, `NFR-03`, `MEM-02`. `FR` and `NFR` are for functional and non-functional requirements. A facet may declare its own prefix, such as `MEM` for membership rules; the feature overview lists each facet's prefixes.
- IDs are unique within the feature and never reused, even after the unit is removed. A new unit takes the next free number for its prefix, checked against the feature spec, the change archive and the changes in flight.
- A unit keeps its ID when it moves between facet specs of the same feature. A unit that moves to another feature keeps its ID when the receiving feature has not used it, and otherwise takes the next free ID there. See [Moving a unit](changes-and-deltas.md#moving-a-unit).
- A scenario file at the feature root is a spec unit as a whole file, named by its path, such as `scenarios/invitation-responses.feature`. A story file a change revises is treated the same way, as a whole-file unit named by its path.

### Stories and scenarios at the feature root

`stories/` and `scenarios/` at the feature root hold the stories and platform-level scenarios of shipped behavior. Canonization moves here the story and scenario files a change's reconciled deltas list; a deferred file stays with the archived change. Scenarios at the feature root describe shipped behavior, so a failing one means the implementation and the spec have diverged.

Surface-specific scenarios stay with their app, under `apps/{surface}/docs/features/{feature}/scenarios/`. A change lists the app-local scenario files it adds or changes (see [changes-and-deltas.md](changes-and-deltas.md#app-local-scenario-files)).

## Feature log

Each feature bundle has a `log.md`, the feature log: the feature's dated history and the reasons behind each change. It replaces the changelog tables that PRDs and TRDs used to end with. As an OKF reserved file it has no front matter. Template: `templates/documents/feature-log.md.tmpl`.

Entries are append-only and in date order, oldest first. They sit under date headings in the `## YYYY-MM-DD` form, which OKF v0.3 requires of every `log.md`; entries from the same day share one date heading. OKF v0.3 makes a log a flat list of entries, so an entry has no heading of its own. Each entry is one list item: the event in bold, then what it applies to, with the change, the reason and links nested inside it:

```markdown
## 2026-12-01

- **Canonized:** invite-expiry
  - Change: [invite-expiry](changes/archive/2026-12-01-invite-expiry/)
  - Reason: Invitees left invitations unanswered for weeks, so organizers could not plan.
  - Outcome: Added FR-12 and `scenarios/invitation-expiry.feature`; modified FR-03. Nothing deferred.
  - Links: canonization PR #123
```

Write an entry for each of these events:

| Event | Written by | Records |
|-------|-----------|---------|
| Ratified | The promotion PR | The change, why it is being made, and a link to the promotion PR |
| Shipped | The commit or PR that records the ship signal | The ship signal and a link to its evidence, such as a release, a merged implementation PR or a flag reaching everyone |
| Canonized | The canonization PR | A link to the archived change, what was applied, what changed in meaning with the maintainer's approval, what was deferred and where it went, any rebased delta |
| Decision | Whoever records it | A decision about the feature that no change record holds, such as a spike finding |

Link each entry to something that outlives canonization. `changes/{change}/` is deleted when the change is archived, so a Ratified entry links the promotion PR, a Shipped entry links its evidence, and the Canonized entry links the archive path. A Ratified entry links the promotion PR only: the PR writes the entry, so it can't hold its own merge commit. Resolve the merge commit from the PR when you need it.

A Shipped entry is how a reader tells a Shipped change from a Ratified one: both sit in `changes/{change}/` (ADR 0001). A decision that is hard to reverse, surprising and the result of a real trade-off also gets an ADR; the log entry links it.

Change events go in the log, never in the feature spec.

## Lineage log

`docs/product/features/log.md` is the lineage log: the product-wide record of events that a single feature log can't hold. Template: `templates/documents/lineage-log.md.tmpl`. Its entries use the feature log's format: a `## YYYY-MM-DD` date heading, then one list item for each event. Write an entry, with a reason, for each:

- **Feature split**: one feature becomes two or more.
- **Feature merge**: two or more features become one.
- **Feature drop**: a feature is withdrawn.
- **Dropped change**: a change is withdrawn before it ships, from `shaping/` or from `changes/`. A Shipped change cannot be dropped: withdrawing shipped behavior is a new change that removes it, shaped, ratified and canonized like any other. When the change was Ratified, the drop PR also restores the app-local scenario files its promotion PR revised and deletes the ones it added, with the guards in [changes-and-deltas.md](changes-and-deltas.md#app-local-scenario-files), and the entry lists each under Restored or Removed.
- **Promotion PR closed without merging**: the change returns to `shaping/` or is dropped; say which.

A closed PR can't carry its own entry, so add it in the next commit to the default branch that touches `docs/product/`.

### No stub bundles

A bundle that no longer describes a feature is deleted, not left behind as a stub that points elsewhere. The same holds for a dropped change's directory. The lineage-log entry keeps the history: it names what was removed, why, where its spec units went, and links the last commit that had it, so `git show <sha>:<path>` recovers the content.

A split or merge is shaped and ratified like any other change. The change belongs to one feature, usually the receiving one. Its deltas remove the moving units from the source feature and add them to the receiving one; each delta against a feature other than the change's own uses a feature-qualified target, `deltas/{feature-id}/{facet}.delta.md` (see [changes-and-deltas.md](changes-and-deltas.md#deltas)). The overlap and base checks run against every feature the deltas touch. If a moved unit's ID is already taken in the receiving feature, the unit takes the next free ID there, and the lineage entry maps each old ID to its new one. When canonization leaves a source bundle with no spec units and no stories or scenarios, delete the bundle in the same PR. Canonization that would delete a bundle is refused while that bundle holds any other change in `changes/`, Ratified or Shipped: deleting the bundle would delete that change too. It is refused as well while an uncanonized change in any other feature has feature-qualified deltas that target the bundle: those deltas would have no bundle to apply to. Each such change is first canonized, moved to the receiving feature (or, for a change in another feature, its deltas retargeted there), or dropped with a lineage-log entry; then the lineage change is canonized. A Shipped change in that bundle is canonized or moved, never dropped.

When a change's feature-qualified deltas target a feature that does not exist yet, its promotion PR initializes that bundle like a first version, as a split into a new feature does: a metadata-only feature overview, and a log with a Ratified entry naming the owning change, such as `Ratified: shared-calendars/split-calendar-links`. The change itself belongs to the source feature, and the source's own Ratified entry records the split. The promotion PR also adds a Feature split entry to the lineage log, linking the promotion PR, because the new bundle appears with it. The change's deltas for the new feature write its facet specs and complete its overview, as a first version's deltas do. Canonization refuses a feature-qualified delta whose receiving bundle has no overview or log. The skill's test fixture, `tests/fixtures/feature-split/`, runs a split like this one.

Withdrawing a ratified split follows the no-stub rule. Dropping the owning change also deletes a receiving bundle its promotion PR created, when that bundle holds no other change and no shipped content (spec units, stories or scenarios). The Dropped change entry names the deleted bundle under Removed, with the last commit that had it. A receiving bundle that holds another change stays.

### Worked example: a merge

The product has two features, `shared-calendars` and `calendar-links`. Calendar links turn out to be one more way to share a calendar, so the maintainer merges them. The change `absorb-calendar-links`, shaped in `shaping/shared-calendars--absorb-calendar-links/`, carries two deltas:

- `deltas/sharing.delta.md` adds the units from `calendar-links` to the `sharing.md` facet of `shared-calendars`. `calendar-links` used `FR-01` and `FR-02`, which `shared-calendars` already has, so they arrive as `FR-14` and `FR-15`, the next free numbers once `decline-with-note` has taken `FR-13`.
- `deltas/calendar-links/sharing.delta.md`, a feature-qualified delta, removes every unit `calendar-links/sharing.md` had, with base text. Both features have a `sharing.md` facet, so the qualifier is what says which one each delta targets.

The overlap check for the promotion PR compares these deltas with the changes in flight for both features. A `calendar-links` change that modifies its own `FR-01` overlaps with the merge, which removes it; a `shared-calendars` change that modifies `FR-01` there does not.

When the change is canonized, the canonization PR deletes `features/calendar-links/` and adds to the lineage log:

```markdown
## 2027-01-20

- **Feature merge:** calendar-links into shared-calendars
  - Reason: A calendar link is one way to share a calendar; two features split one concept.
  - Change: [absorb-calendar-links](shared-calendars/changes/archive/2027-01-20-absorb-calendar-links/)
  - Units: calendar-links FR-01 → shared-calendars FR-14; FR-02 → FR-15
  - Removed: `features/calendar-links/`, last present in commit 4f2a9c1
```

No `calendar-links` directory remains. Its history is in this entry, in the archived change and in Git. The skill's test fixture, `tests/fixtures/feature-merge/`, runs a merge like this one.

### Worked example: a dropped change

The change `recurring-invitations` was ratified, then the maintainer withdrew it before it shipped. Its promotion PR had revised the app-local scenario file `apps/web/docs/features/shared-calendars/scenarios/invitation-list.feature`, and no change has edited it since. The PR that drops it deletes `features/shared-calendars/changes/recurring-invitations/`, restores that file from the base text its delta recorded, and adds:

```markdown
## 2027-02-03

- **Dropped change:** shared-calendars/recurring-invitations
  - Reason: Usage showed organizers re-invite per event; the series model added cost without demand.
  - State when dropped: Ratified
  - Removed: `features/shared-calendars/changes/recurring-invitations/`, last present in commit 9b07e3d
  - Restored: `apps/web/docs/features/shared-calendars/scenarios/invitation-list.feature`, to its text before the promotion PR
```
