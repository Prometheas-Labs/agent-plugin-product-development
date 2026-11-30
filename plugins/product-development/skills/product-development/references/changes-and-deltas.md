# Changes and Deltas

Load this reference when you shape, promote, check or canonize a change to a feature. It defines the change and delta contract: what a change holds, the delta format, spec-unit IDs and base text, the change states, and the overlap and base checks. Where a feature's documents live is in [feature-bundles.md](feature-bundles.md). Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

## What a change is

A change is one bounded addition to or revision of a feature, including the feature's first version. Every PRD and TRD describes a change:

- The **PRD** says what the change does and why.
- The **TRD** says how the change will be built.
- The **deltas** list the spec units the change adds, modifies or removes in the feature spec.
- The change's own **stories** and **scenarios** describe the behavior it adds or revises.

A change record is dated history: it describes work that has not shipped when it is written, and reads as the record of that work afterwards. Planning tense is correct in its PRD and TRD. Delta text is the exception: canonization applies it to the feature spec word for word, so it is written in the feature spec's durable tense (see [feature-bundles.md](feature-bundles.md#durable-tense)).

### Classifying the work

Before shaping, classify what discovery found. Each class is a change, or a lineage event carried by a change:

| Classification | Path |
|----------------|------|
| Independent new feature | A change in `shaping/` that creates a new feature bundle when ratified |
| Incremental amendment | A small change, with deltas against the existing feature spec |
| Evolution or migration | A change in `shaping/` whose shaping document names its target feature with `x-amends: {feature}`. The ratified feature spec stays in force while the change is worked out. |
| Fundamental change | A change whose deltas replace most of the feature's spec units, or a lineage event (split, merge or drop) recorded in the lineage log `features/log.md` |

There is no competing feature directory for work on an existing feature. Work that evolves a feature is a change to that feature's bundle, so the feature keeps one lineage. Creating a new feature beside an existing one, or splitting one, is a decision the maintainer makes through the promotion PR.

### Provenance

The shaping document records why the change is being made and on what evidence, and the PRD carries that record forward, so the reasons outlive canonization. Fill in each row; write "none" rather than leave one out.

| Record | What it holds |
|--------|---------------|
| Current artifacts | The feature spec units, contracts and package or API surfaces the change touches, and the implementation constraints it works within |
| Affected consumers | Upstream and downstream owners, surfaces and integrations the change affects, and the follow-up each one needs |
| Compatibility constraints | Public, package, API and data compatibility the change must keep, its migration effect, and who owns any migration work |
| Decisions | Each stakeholder decision: who decided what, and when, the reason, and the assumptions still unresolved |
| Evidence | Internal evidence (issues, reviews, tests, incidents, consumer requirements) and external sources, each with a direct link and the claim each source supports |
| Rejected alternatives | Each alternative considered and why it lost, including keeping the current boundary and creating an independent feature |
| Non-goals and boundaries | For the active delivery team: the scope, refactors and adjacent clean-up the change excludes, and the boundaries its implementation must not cross |

Discovery is not approval: the record informs the maintainer's decision, and the promotion PR is where it is made.

## Change states

A change's state comes from its path, plus two recorded signals:

| State | Where the change sits | Signal | OKF `status` |
|-------|----------------------|--------|--------------|
| Idea | `ideas/` | — | `draft` |
| Shaping | `shaping/{feature}--{change}/` | — | `draft` |
| In review | `shaping/{feature}--{change}/` | Its promotion PR is open | `draft` |
| Ratified | `features/{feature}/changes/{change}/` | Its promotion PR merged | `stable` |
| Shipped | `features/{feature}/changes/{change}/` | A feature-log entry records the ship signal | `stable` |
| Canonized | `features/{feature}/changes/archive/YYYY-MM-DD-{change}/` | — | `deprecated` |
| Dropped | Deleted | A lineage-log entry records the drop and its reason | — |

Ratified and Shipped share a path. Read the feature log to tell them apart: a Shipped change has a Shipped entry. In review is read from the forge, not the tree.

A Shipped change cannot be dropped. Its behavior is live, so withdrawing it is a new change whose deltas remove that behavior, canonized like any other.

## Naming

- `{change}` is lowercase kebab-case and names what the change does: `invite-expiry`, `decline-with-note`. A feature's first version is a change like any other; name it for what it delivers.
- `archive` is reserved: `features/{feature}/changes/archive/` holds the change archive, so a change named `archive` would be promoted into it. No change takes that name; promotion refuses it ([ratification.md](ratification.md#1-prepare-the-promotion-pr)).
- A change name is unique within its feature, including the change archive. Two features may each have a change of the same name, so a change is identified by its feature and name, written `{feature}/{change}`, such as `calendar-links/link-expiry`. Checks, reports and logs that span more than one feature name changes this way.
- While shaped, a change lives in `shaping/{feature}--{change}/`, one directory per change. `{feature}` is the feature it creates or amends. A shaping directory never holds more than one change.
- A change to an existing feature names it in its shaping document's front matter, `x-amends: {feature}`. A change that creates a feature has no `x-amends`.

## Change directory

```
shaping/{feature}--{change}/           while shaped and in review
  {change}.md                          shaping document (type: shaping)
  PRD.md                               type: prd
  TRD.md                               type: trd
  deltas/{facet}.delta.md              type: delta
  deltas/{feature-id}/{facet}.delta.md type: delta, against another feature
  stories/US-<NNN>-<short-name>.md     type: story
  scenarios/*.feature
  {feature-id}/stories/, {feature-id}/scenarios/
                                       files the change adds to another feature

features/{feature}/changes/{change}/   once ratified, until canonized
  (the same files)
```

The promotion PR moves the PRD, TRD, deltas, stories and scenarios from the shaping directory to `features/{feature}/changes/{change}/`, sets their `status` to `stable`, adds a Ratified entry to the feature log in the [log format](feature-bundles.md#feature-log), and deletes the shaping directory. The shaping document either moves with the change or is absorbed into the PRD; the PRD keeps the provenance record either way. For a new feature, the promotion PR also creates the feature bundle: a metadata-only feature overview that claims no behavior (see [feature-bundles.md](feature-bundles.md#feature-bundle-layout)), `log.md` and `changes/`. A split into a new feature initializes the receiving bundle the same way (see [feature-bundles.md](feature-bundles.md#no-stub-bundles)).

## Deltas

A delta lists the spec units a change adds, modifies or removes in one feature spec document. Write one delta per document the change touches:

- `deltas/{facet}.delta.md` targets the facet spec `{facet}.md`.
- `deltas/{feature}-spec.delta.md` targets the feature overview. A change that alters the overview outside its units, such as completing a metadata-only overview or adding a Facets row for a new facet, rewrites the whole document with a `DOCUMENT` entry holding `Base text:` and `New text:`.
- A delta that writes a new facet spec targets a document that does not exist yet. It opens with a `DOCUMENT` entry whose `Text:` holds the facet's front matter (`type`, `title`, `description`, `status`, `tags`), title and summary; canonization writes the facet from that entry and the delta's added units. Units for a missing document without a `DOCUMENT` entry are refused.
- `deltas/{feature-id}/{facet}.delta.md` targets `features/{feature-id}/{facet}.md`, a document in another feature. Every delta that touches a feature other than the change's own uses this feature-qualified target, as a merge or split does. Without the qualifier, `deltas/sharing.delta.md` could not tell the change's own `sharing.md` from another feature's. A qualified delta's heading is `# Delta: {feature-id}/{facet}.md`, and its whole-file unit paths are relative to that feature's root. A story or scenario file it adds sits in the change under `{feature-id}/stories/` or `{feature-id}/scenarios/`.
- No delta targets a reserved `index.md` or `log.md`: canonization refuses `index.delta.md` and `log.delta.md`, qualified or not.

Checks and reports name a unit in another feature with its feature, such as `calendar-links/FR-01`, and a change in another feature the same way, such as `calendar-links/link-expiry`.

List each story and scenario file the change adds or revises in the delta of the facet whose behavior it covers. Template: `templates/documents/delta.md.tmpl`.

### Format

A delta has up to three unit sections, `## ADDED`, `## MODIFIED` and `## REMOVED`, with one `###` entry per spec unit, and may open with a `## DOCUMENT` section for the whole document and end with a `## App-local scenario files` section. An entry's heading is the unit's ID, or the path of a whole-file unit relative to the feature root. Unit text sits in a fenced block (`~~~markdown`, or `~~~gherkin` for a scenario file) exactly as it reads, or will read, in the feature spec, heading included.

Fences follow CommonMark. The outer fence is a run of three or more tildes (or backticks), and the payload ends at the first line that holds only a run of the same character at least as long. When the unit itself contains a fenced block, make the outer fence longer than every fence inside it: wrap a unit that contains `~~~` in `~~~~markdown` and `~~~~`. A line of text after a payload's closing fence means an inner fence closed it early; the delta is refused.

`Section:` names the heading of the section an added unit joins, and it must name exactly one heading in the target document. When two sections share a title, such as a `Requirements` section under both `Members` and `Guests`, give the heading path instead: `Section: Guests > Requirements`. An anchor that matches more than one heading is refused at the base check, and nothing is applied. A plain title that matches no heading starts a new `##` section at the end of the document.

| Section | Entry holds |
|---------|-------------|
| `ADDED` | `Section:` the heading, or heading path, of the feature spec section the unit joins, then `Text:` and the unit. A whole-file unit holds nothing more: its content is the file in the change's `stories/` or `scenarios/`. A reconciled entry for a changed or split file carries `Text:` with the file as canonization writes it at the feature root (see [Deferred stories and scenarios](#deferred-stories-and-scenarios)). |
| `MODIFIED` | `Base text:` and the unit as it stood when the delta was written, then `New text:` and the unit as the change leaves it. A whole-file unit holds only the base text; the new version is the file in the change. A reconciled entry for a changed, rebased or split file adds `New text:` with the file as canonization writes it at the feature root, and a rebased one also records the feature-root file as it now stands as its `Base text:`. |
| `REMOVED` | `Base text:` and the unit as it stood when the delta was written. |
| `App-local scenario files` | One entry per app-local scenario file, headed by its path from the repository root: `Base text:` with the file before the change for a revised file, nothing for an added one (see [App-local scenario files](#app-local-scenario-files)). |
| `DOCUMENT` | No `###` entry. `Text:` and the front matter, title and summary of a document the delta writes; or `Base text:` and `New text:` with the whole document, before and after, for a rewrite. A rewrite holds no other entries. |

```markdown
---
type: delta
title: Invitations delta for invite-expiry
description: Spec units the invite-expiry change adds and modifies in the invitations facet.
status: stable
---

# Delta: invitations.md

## ADDED

### FR-12

Section: Requirements

Text:

~~~markdown
### FR-12 Invitation expiry

An invitation that has no response 14 days after it was sent expires. The organizer is told when an invitation expires.
~~~

### scenarios/invitation-expiry.feature

### stories/US-007-invitation-expiry.md

## MODIFIED

### FR-03

Base text:

~~~markdown
### FR-03 Invitation responses

An invitee can accept or decline an invitation. An accepted invitation adds the event to the invitee's calendar.
~~~

New text:

~~~markdown
### FR-03 Invitation responses

An invitee can accept or decline an invitation. An accepted invitation adds the event to the invitee's calendar. An expired invitation cannot be accepted.
~~~
```

Rules:

- Name every unit the change touches. A unit missing from the deltas is not changed by canonization.
- Copy base text from the current feature spec when the delta is written, without editing it. Base text is the record the base check compares against.
- A new unit takes the next free number for its prefix (see [feature-bundles.md](feature-bundles.md#spec-units)). The PRD uses the same IDs for the requirements it adds or revises, so each PRD requirement traces to the unit it becomes.
- Write `Text:` and `New text:` in durable tense. Words such as "will", "now", "no longer" or "new" do not belong in delta text, because they would land in the feature spec.
- Every story and scenario file the change adds or revises is a whole-file unit with its own entry: `ADDED` for a file new to the feature root, `MODIFIED` for a revised one. The overlap and base checks cover it, and canonization moves only the files the reconciled deltas list, so each file follows the coverage accounting. A change that holds a file its deltas don't list cannot be canonized.

### Moving a unit

A unit that moves to another facet, or to another feature, is a `REMOVED` entry, with base text, in the delta of the document it leaves, and an `ADDED` entry in the delta of the document it joins.

- **Between facets of one feature**, the unit keeps its ID: the base check accepts an `ADDED` ID that the same change removes from the same feature.
- **Into another feature**, the unit keeps its ID when the receiving feature has not used it, checked against its feature spec, its change archive and its changes in flight. Otherwise it takes the next free ID there; the PRD maps the old ID to the new one, and the lineage-log entry records the mapping.

The overlap check reads the pair as the change's own move. It reports the unit only when another change touches it too, and then says the change `moves` it.

### App-local scenario files

Surface-specific scenarios stay with their app, under `apps/{surface}/docs/features/{feature}/scenarios/`, and are written before promotion. The change lists each app-local scenario file it adds or changes in a `## App-local scenario files` section of the relevant delta, one `###` entry per file, headed by its path from the repository root. An entry for a file the change revises holds `Base text:` with the file as it stood before the change; an entry for a file the change adds holds nothing more. At promotion, the recorded base text equals the file as it stood immediately before the promotion PR merged, at the merge commit's first parent (`git show <merge-sha>^1:<path>`), and a file the change adds is absent there. When another change revised the file after the base text was recorded, the promotion PR rebases the base text before it merges. These entries are not whole-file units: the promotion PR edits the files in place, so canonization does not move them. Read an app-local scenario as it stood at the promotion PR's merge commit, resolved from the PR (`git show <merge-sha>:<path>`), because a later change may already be editing the working copy. The overlap check compares these paths too.

Canonization accounts for each app-local file as it does for the change's other scenario files:

- **Shipped:** the reconciled delta keeps the file's entry as listed, and the file stays as the promotion PR left it.
- **Deferred:** the reconciled delta drops the entry, and the canonization PR restores it from the recorded base text, or deletes a file the change added.
- **Partly shipped:** the reconciled entry carries `New text:` with the base text plus the shipped scenarios, and the canonization PR writes that text.

Before it restores or rewrites a file, canonization compares it with the file at the promotion PR's merge commit; if another change has edited it since, canonization refuses and the maintainer reconciles the file. Likewise, canonization refuses a deferral whose recorded base text differs from the file at the merge commit's first parent, or that deletes a file present there: putting back a stale base would undo another change's revision. The shaping item a deferral creates starts from the file at the promotion PR's merge commit.

Dropping a Ratified change undoes its app-local edits in the drop PR, since the promotion PR made them on the default branch. For each app-local scenario file the ratified deltas list, the drop PR restores each revised file from its recorded base text and deletes each file the change added, under the same guards as a deferral: the file must still read as the promotion PR's merge commit left it, and the recorded base text must equal the file at the merge commit's first parent. If another change has edited the file since, restoring the base would undo that edit, so the drop PR refuses that file and the maintainer reconciles it, removing only the dropped change's edits and keeping the later ones. A change dropped before its promotion PR merged made no app-local edits on the default branch.

## A change's stories and scenarios

A change carries its own stories and scenarios until it is canonized. The feature root keeps only stories and scenarios of shipped behavior, so an expectation that has not shipped never sits beside shipped ones, and anyone reading `scenarios/` at the feature root reads only what the product does.

Worked example. The `shared-calendars` feature root has `stories/US-001-respond-to-invitation.md` and `scenarios/invitation-responses.feature`. The change `invite-expiry` adds a story and a scenario, and the change `decline-with-note` adds a story and revises the existing scenario file:

```
features/shared-calendars/
  stories/US-001-respond-to-invitation.md        shipped
  scenarios/invitation-responses.feature         shipped
  changes/invite-expiry/
    stories/US-007-invitation-expiry.md          added by the change
    scenarios/invitation-expiry.feature          added by the change
  changes/decline-with-note/
    stories/US-008-decline-with-note.md          added by the change
    scenarios/invitation-responses.feature       the change's revised version
```

`decline-with-note`'s delta lists `scenarios/invitation-responses.feature` under `MODIFIED`, with the shipped file as its base text. Until `decline-with-note` is canonized, the shipped version stays at the feature root. At canonization the revised file replaces the shipped one and the added story moves to the feature root, because the reconciled deltas list each of them. The archived change keeps its PRD, TRD and deltas, and any story or scenario file the accounting deferred.

### Deferred stories and scenarios

Canonization's accounting decides each story and scenario file, as it decides each requirement:

- **Shipped:** the reconciled delta keeps the file's entry as listed, and canonization moves the change's file to the feature root.
- **Changed:** the reconciled entry carries the approved file as its text, `Text:` for an added file or `New text:` for a revised one, and canonization writes that text at the feature root. The change's own file, with the ratified expectation, stays in the archived change. Moving it would publish the expectation that did not ship.
- **Rebased:** a revised file whose feature-root version drifted since the delta was written, usually because another change canonized an edit to it, fails the base check. Its reconciled entry is rebased like a spec unit, with the maintainer confirming any change in meaning: `Base text:` holds the file as it now stands at the feature root, and `New text:` holds the change's revision applied on top of it, which canonization writes at the feature root. The change's own file stays in the archived change.
- **Deferred:** the reconciled delta drops the file's entry. The file stays in the archived change, and the shaping item the deferral creates starts from a copy of it. A deferred file never reaches the feature root.
- **Partly shipped:** a file that holds both shipped and deferred scenarios is split. The reconciled entry carries the shipped scenarios as its text, `Text:` for an added file or `New text:` for a revised one, and canonization writes that text at the feature root. The change's own file, with the deferred scenarios, stays in the archived change for the shaping item. A story whose acceptance criteria shipped only in part is split the same way. A split file that also changed or was rebased carries a single text with all of it.
- **App-local scenario files:** the promotion PR edited them in place, so a deferral restores the file from its recorded base text (see [App-local scenario files](#app-local-scenario-files)).
- **`DOCUMENT` entries:** their text is reconciled like a changed unit, with the maintainer's approval. A description, summary or Facets row that describes deferred behavior is rewritten to describe only what shipped, and links to deferred facet specs, stories or scenarios are removed. A facet spec whose units are all deferred is not written: its delta is left out of the reconciled deltas and stays in the archived change. Canonization resolves every relative link in `DOCUMENT` text, including `./` forms, against the bundle as it will be after canonization, and refuses a link that does not resolve. The rule covers reference-style links: each link reference definition's target resolves the same way. A link to an existing document the change leaves alone resolves; a link to a deferred facet spec, story or scenario, to a file the change removes, or to an app-local scenario file the deferral deletes, does not. The first-version fixture, `tests/fixtures/first-version/`, defers a whole facet this way.

## Overlap check

The overlap check finds concurrent changes that target the same spec units, so the maintainer can sequence or combine them before either is ratified.

**When:** when a change's promotion PR is prepared, and again just before it merges.

**Compare** the change's deltas against every other change that has not been canonized and touches a feature the deltas touch. For each such feature, that is its ratified and shipped changes in `features/{feature}/changes/`, its changes in `shaping/{feature}--*/`, its open promotion PRs, and any change to another feature whose feature-qualified deltas target it. Compare units by feature and ID: `FR-01` in `shared-calendars` and `FR-01` in `calendar-links` are two units. Compare changes by feature and name: `calendar-links/link-expiry` and `shared-calendars/link-expiry` are two changes. Report every unit that:

- another change also modifies or removes;
- another change adds with the same ID, even when the two units mean different things;
- is added with an ID the receiving feature's spec or change archive already uses;
- is a whole-file unit, or an app-local scenario path, that another change also touches.

**Report** to the maintainer in the promotion PR:

```markdown
| Unit | This change | Other change | Other change's state |
|------|-------------|--------------|----------------------|
| FR-03 | modifies | invite-expiry modifies | Ratified |
| FR-12 | adds "Decline notes" | invite-expiry adds "Invitation expiry" | Ratified |
```

The design-level open-questions check runs at the same two points: no open `design` or `none yet` question may name the change unless its deferral is approved ([open-questions.md](open-questions.md)).

**Resolve:** the maintainer either orders the changes, so the later one is rebased at its canonization, or combines them into one change. Two changes adding the same ID always end with one of them renumbered before its promotion PR merges. When no overlap is found, the promotion PR says so in one line.

## Base check

The base check finds drift between a delta's base text and the current feature spec, so the delta can be rebased before canonization overwrites anything.

**When:** at canonization, before the deltas are applied, and again just before the canonization PR merges, against the latest feature spec on the default branch.

**Check** each delta entry against the feature it targets: the change's own feature, or the feature a feature-qualified delta names.

- `MODIFIED` and `REMOVED` unit: the recorded base text matches the unit in the feature spec, ignoring trailing whitespace.
- `MODIFIED` and `REMOVED` whole-file unit: the base text matches the file at the feature root.
- `DOCUMENT` entry: a document the delta writes does not exist yet; a rewritten document matches its base text.
- `ADDED` unit: no unit in the target feature's spec has its ID, unless the same change removes that ID from that feature ([a move](#moving-a-unit)), and its `Section:` anchor names at most one heading in the target document. `ADDED` whole-file unit: no file exists at its path at the feature root.
- Unit IDs are unique per feature after the change: with every delta applied, each ID appears once across the feature's spec documents. Two entries that add the same free ID, in different facets or the same one, are refused; a move leaves exactly one copy.

**Rebase** when a unit has drifted: write the change's edit again on top of the unit as it now stands, so the result keeps both the other change's edits and this one's. The maintainer confirms any change in meaning. The canonization applies the rebased text; the archive keeps the deltas as they were ratified, and the Canonized log entry records the rebase. An `ADDED` ID that is now taken is renumbered, with the PRD's references to it.

## Worked example: two parallel changes

The `shared-calendars` feature has an `invitations.md` facet spec with three units:

```markdown
### FR-03 Invitation responses

An invitee can accept or decline an invitation. An accepted invitation adds the event to the invitee's calendar.

### FR-04 Invitation delivery

An invitation is delivered to the invitee by email and in the app.

### FR-05 Response visibility

The organizer sees each invitee's response.
```

Two changes are shaped at the same time:

- **`invite-expiry`** adds `FR-12 Invitation expiry` and modifies `FR-03` to add "An expired invitation cannot be accepted."
- **`decline-with-note`** adds `FR-12 Decline notes`, modifies `FR-03` to let an invitee add a note when declining, and modifies `FR-05` so the organizer sees any decline note.

**1. Overlap check, `invite-expiry`'s promotion PR.** `decline-with-note` is still in `shaping/`. The check reports `FR-03` (both modify) and `FR-12` (both add). The maintainer rules: `invite-expiry` goes first, and `decline-with-note` renumbers its unit. `invite-expiry`'s promotion PR merges; it is Ratified.

**2. Overlap check, `decline-with-note`'s promotion PR.** Its delta now adds `FR-13 Decline notes`. The check still reports `FR-03`, already ordered by the maintainer; the PR records the ordering and merges. Both changes are Ratified, and both deltas record the same base text for `FR-03`: the sentence pair above.

**3. Canonize `invite-expiry`.** It ships first. Its base check passes: `FR-03` still matches its base text and `FR-12` is free. Canonization adds `FR-12`, rewrites `FR-03`, moves its story and scenario to the feature root and archives the change as `changes/archive/2026-12-01-invite-expiry/`.

**4. Canonize `decline-with-note`.** Its base check fails on `FR-03`: the feature spec now ends with "An expired invitation cannot be accepted.", which the recorded base text lacks. Applying the delta as ratified would silently drop `invite-expiry`'s sentence. The delta is rebased instead:

```markdown
### FR-03 Invitation responses

An invitee can accept or decline an invitation, and can add a note when declining. An accepted invitation adds the event to the invitee's calendar. An expired invitation cannot be accepted.
```

The maintainer confirms the meaning is unchanged: both edits stand. The base check passes on the rebased delta, canonization applies it, and `FR-03` keeps the first change's edit along with the second's. The archive `changes/archive/2026-12-15-decline-with-note/` keeps the delta as ratified, and the Canonized log entry records the rebase.

The skill's test fixture, `tests/fixtures/two-canonizations/`, runs exactly these two canonizations.

## Shipping and canonization

Each project names its **ship signal**, the event that makes a change live: a merge to the default branch, a release, a feature flag reaching everyone. Before it fires, whoever fires it runs the release-level open-questions check ([open-questions.md](open-questions.md)); when merging the implementation PR is the ship signal, the implementation workflow runs it before that merge. When it fires, a Shipped entry in the feature log records the evidence. The change stays in `changes/{change}/`; it is now Shipped, and canonization is due.

**Canonization** makes the shipped change part of the feature spec. It accounts for each requirement, scenario and `DOCUMENT` entry in the change as shipped, changed or deferred, runs the base check, applies the deltas as reconciled with that accounting, moves the story and scenario files the reconciled deltas list to the feature root, archives the change to `changes/archive/YYYY-MM-DD-{change}/` dated the day of canonization, and writes a Canonized entry in the feature log. Deferred units, including deferred story and scenario files, are left out of the spec and become shaping items; changed units carry the text the maintainer approved. The archive keeps the content of the ratified deltas as approved; canonization changes only their OKF `status`, from `stable` to `deprecated`, as it does for every document in the archived change.

The canonization workflow, step by step with a worked example, is in [canonization.md](canonization.md). This reference defines the contract it consumes.

## Changing a ratified change

A ratified change records an approval, so a change in its meaning needs one too. Draft the revision in `shaping/{feature}--{change}/` and, with the maintainer's approval, open a promotion PR for it. Its destination, `changes/{change}/`, already exists, so promotion stops and the maintainer decides how the revision lands. Edits that don't change meaning (typos, links, clarifications) may go in directly.
