# Changes and Deltas

Load this reference when you shape, promote, check or canonize a change to a feature. It defines the contract for changes and deltas: what a change holds, the delta format, change states, and the overlap and base checks. Where a feature's documents live is in [feature-bundles.md](feature-bundles.md). Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

You, the agent doing the work, make the checks in this reference. Where a rule says **stop**, apply nothing and go on only once the problem is fixed. Take it to the maintainer when the rule says so, when it doesn't say how to fix the problem, or when a [stop condition](../SKILL.md#stop-conditions) applies.

## What a change is

A change is one bounded addition to or revision of a feature, including the feature's first version. Every PRD and TRD describes a change:

- The **PRD** says what the change does and why.
- The **TRD** says how the change will be built.
- The **deltas** list the spec units the change adds, modifies or removes in the feature spec.
- The change's own **stories** and **scenarios** describe the behavior it adds or revises.

A change record is dated history. It describes work that has not shipped when it is written, so planning tense is correct in its PRD and TRD. Delta text is the exception: canonization applies it to the feature spec word for word, so write it in the feature spec's [durable tense](feature-bundles.md#durable-tense).

### Classifying the work

Classify what discovery found before you shape it. Each class is a change, or a lineage event carried by a change:

| Classification | Path |
|----------------|------|
| Independent new feature | A change in `shaping/` that creates a new feature bundle when ratified |
| Incremental amendment | A small change, with deltas against the existing feature spec |
| Evolution or migration | A change in `shaping/` whose shaping document names its target feature with `x-amends: {feature}`. The ratified feature spec stays in force while the change is worked out. |
| Fundamental change | A change whose deltas replace most of the feature's spec units, or a lineage event (split, merge or drop) recorded in the lineage log `features/log.md` |

Work that evolves a feature is a change to that feature's bundle, so the feature keeps one lineage. Never create a competing feature directory for it. The maintainer decides, through the promotion PR, whether to create a new feature beside an existing one or to split one.

A fundamental change is the right class when the work:

- replaces the underlying technology, such as one analytics vendor with another;
- fundamentally changes the privacy or consent model;
- rearchitects the feature so far that most of its spec units would be rewritten;
- splits one feature into several, or merges several into one.

This is a judgment. If the volume of changes would confuse someone who reads the deltas against the current feature spec, treat the work as a fundamental change and say so in the PRD.

### Provenance

The shaping document records why the change is being made and on what evidence. The PRD carries that record forward, so the reasons outlive canonization. Fill in every row, and write "none" rather than leave one out.

| Record | What it holds |
|--------|---------------|
| Current artifacts | The feature spec units, contracts and package or API surfaces the change touches, and the implementation constraints it works within |
| Affected consumers | Upstream and downstream owners, surfaces and integrations the change affects, and the follow-up each one needs |
| Compatibility constraints | Public, package, API and data compatibility the change must keep, its migration effect, and who owns any migration work |
| Decisions | Each stakeholder decision: who decided what, and when, the reason, and the assumptions still unresolved |
| Evidence | Internal evidence (issues, reviews, tests, incidents, consumer requirements) and external sources, each with a direct link and the claim each source supports |
| Rejected alternatives | Each alternative considered and why it lost, including keeping the current boundary and creating an independent feature |
| Non-goals and boundaries | For the active delivery team: the scope, refactors and adjacent clean-up the change excludes, and the boundaries its implementation must not cross |

Discovery is not approval. The record informs the maintainer, who decides in the promotion PR.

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

- **Ratified or Shipped?** They share a path. Read the feature log: a Shipped change has a Shipped entry.
- **In review?** Read it from the forge, not the tree.
- **A Shipped change cannot be dropped.** Its behavior is live. To withdraw it, shape a new change whose deltas remove that behavior, and canonize that change like any other.

## Naming

- `{change}` is lowercase kebab-case and names what the change does: `invite-expiry`, `decline-with-note`. Name a feature's first version for what it delivers, too.
- `archive` is reserved, because `features/{feature}/changes/archive/` holds the change archive. If a change has that name, stop the promotion ([ratification.md](ratification.md#1-prepare-the-promotion-pr)).
- A change name is unique within its feature, including the change archive. Two features may each have a change of the same name, so a change is identified as `{feature}/{change}`, such as `calendar-links/link-expiry`. Use that form in every check, report and log that spans more than one feature.
- While shaped, a change lives in `shaping/{feature}--{change}/`, where `{feature}` is the feature it creates or amends. Use one directory per change, never more than one change in a directory.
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

The promotion PR:

1. Moves the PRD, TRD, deltas, stories and scenarios from the shaping directory to `features/{feature}/changes/{change}/`.
2. Moves the shaping document with them, or absorbs it into the PRD. The PRD keeps the provenance record either way.
3. Sets the moved documents' `status` to `stable`.
4. Adds a Ratified entry to the feature log in the [log format](feature-bundles.md#feature-log).
5. Deletes the shaping directory.
6. For a new feature, also creates the feature bundle: a metadata-only feature overview that claims no behavior ([layout](feature-bundles.md#feature-bundle-layout)), `log.md` and `changes/`. A split into a new feature initializes the receiving bundle the same way ([feature-bundles.md](feature-bundles.md#no-stub-bundles)).

## Deltas

A delta lists the spec units a change adds, modifies or removes in one feature spec document. Write one delta per document the change touches:

| Delta file | Target |
|------------|--------|
| `deltas/{facet}.delta.md` | The facet spec `{facet}.md` |
| `deltas/{feature}-spec.delta.md` | The feature overview |
| `deltas/{feature-id}/{facet}.delta.md` | `features/{feature-id}/{facet}.md`, a document in another feature |

Never write a delta for a reserved `index.md` or `log.md`. If canonization finds an `index.delta.md` or `log.delta.md`, qualified or not, stop.

**A change to the overview outside its units**, such as completing a metadata-only overview or adding a Facets row for a new facet, rewrites the whole document with a `DOCUMENT` entry that holds `Base text:` and `New text:`.

**A delta that writes a new facet spec** targets a document that does not exist yet. Open it with a `DOCUMENT` entry whose `Text:` holds the facet's front matter (`type`, `title`, `description`, `status`, `tags`), title and summary. Canonization writes the facet from that entry and the delta's added units. If a delta has units for a missing document and no `DOCUMENT` entry, stop.

**A delta against another feature** always uses the feature-qualified path, as in a merge or split. The qualifier is what tells another feature's `sharing.md` from the change's own.

- Its heading is `# Delta: {feature-id}/{facet}.md`.
- Its whole-file unit paths are relative to that feature's root.
- A story or scenario file it adds sits in the change under `{feature-id}/stories/` or `{feature-id}/scenarios/`.
- Checks and reports name a unit in another feature with its feature, such as `calendar-links/FR-01`, and a change in another feature the same way, such as `calendar-links/link-expiry`.

List each story and platform-level scenario file the change adds or revises in the delta of the facet whose behavior it covers. Template: `templates/documents/delta.md.tmpl`.

### Format

A delta has up to five sections. `DOCUMENT` comes first and `App-local scenario files` last. Leave out the ones it doesn't need.

| Section | Entries | Each entry holds |
|---------|---------|------------------|
| `## DOCUMENT` | None; the section is the entry | To write a document: `Text:` with its front matter, title and summary. To rewrite one: `Base text:` and `New text:`, each with the whole document. A rewrite holds no other entries. |
| `## ADDED` | One `###` per unit | `Section:` the heading the unit joins, then `Text:` and the unit |
| `## MODIFIED` | One `###` per unit | `Base text:` and the unit as it stood when the delta was written, then `New text:` and the unit as the change leaves it |
| `## REMOVED` | One `###` per unit | `Base text:` and the unit as it stood when the delta was written |
| `## App-local scenario files` | One `###` per file | See [App-local scenario files](#app-local-scenario-files) |

Under `ADDED`, `MODIFIED` and `REMOVED`, an entry's heading is the unit's ID, or a whole-file unit's path relative to the feature root.

**Whole-file units** hold less, because the file in the change's `stories/` or `scenarios/` is the new text. An `ADDED` file's entry is only its heading. A `MODIFIED` file's entry holds only `Base text:`, as a `REMOVED` one does. At canonization a reconciled entry may carry the file's text as well ([Reconciling at canonization](#reconciling-at-canonization)).

**Unit text** sits in a fenced block, `~~~markdown`, or `~~~gherkin` for a scenario file. Write it exactly as it reads, or will read, in the feature spec, heading included.

**Fences** follow CommonMark. The outer fence is a run of three or more tildes or backticks, and the payload ends at the first line that holds only a run of the same character at least as long. Make the outer fence longer than every fence inside the unit: wrap a unit that contains `~~~` in `~~~~markdown` and `~~~~`. A line of text after a payload's closing fence means an inner fence closed it early. Stop and lengthen the outer fence.

**`Section:`** names a heading in the target document:

| The anchor | Result |
|------------|--------|
| Matches one heading | The unit joins that section |
| Is a plain title that matches no heading | The unit starts a new `##` section at the end of the document |
| Matches more than one heading, such as `Requirements` under both `Members` and `Guests` | Stop at the base check and apply nothing. Give the heading path instead: `Section: Guests > Requirements`. |
| Is a heading path that matches no heading | Stop at the base check and apply nothing |

An example:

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

- **Name every unit the change touches.** Canonization does not change a unit that is missing from the deltas.
- **Copy base text** from the current feature spec when you write the delta, without editing it. The base check compares against it.
- **Number a new unit** with the next free number for its prefix ([feature-bundles.md](feature-bundles.md#spec-units)). The PRD uses the same IDs for the requirements it adds or revises, so each PRD requirement traces to the unit it becomes.
- **Write `Text:` and `New text:` in durable tense.** Words such as "will", "now", "no longer" or "new" would land in the feature spec.
- **Give every story and platform-level scenario file the change adds or revises its own whole-file entry:** `ADDED` for a file new to the feature root, `MODIFIED` for a revised one. The overlap and base checks cover these entries, and canonization moves only the files the reconciled deltas list. A change that holds a file its deltas don't list cannot be canonized. App-local scenario files are listed [separately](#app-local-scenario-files).

### Moving a unit

To move a unit to another facet or another feature, write two entries: a `REMOVED` entry, with base text, in the delta of the document it leaves, and an `ADDED` entry in the delta of the document it joins.

- **Between facets of one feature**, the unit keeps its ID. The base check accepts an `ADDED` ID that the same change removes from the same feature.
- **Into another feature**, the unit keeps its ID if the receiving feature has not used it in its feature spec, its change archive or its changes in flight. Otherwise it takes the next free ID there, the PRD maps the old ID to the new one, and the lineage-log entry records the mapping.

The overlap check reads the pair as the change's own move. It reports the unit only when another change touches it too, and then says the change `moves` it.

### App-local scenario files

Surface-specific scenarios stay with their app, in `apps/{surface}/docs/features/{feature}/scenarios/`. Write them before promotion. The promotion PR edits them in place, so canonization does not move them, and they are not whole-file units.

**List each file** the change adds or changes in the relevant delta, under `## App-local scenario files`. Head its `###` entry with its path from the repository root.

| File | The entry holds |
|------|-----------------|
| Revised | `Base text:` with the file as it stood before the change |
| Added | Nothing more |

The overlap check compares these paths too.

**Keep the base text current until the merge.** When the promotion PR merges, the recorded base text must equal the file as it stood immediately before. That is the file at the merge commit's first parent, `git show <merge-sha>^1:<path>`, where an added file must be absent. If another change revises the file after you record its base text, rebase the base text in the promotion PR before it merges.

**Read a promoted scenario at the merge commit**, `git show <merge-sha>:<path>`. A later change may already be editing the working copy.

**At canonization**, account for each file as for the change's other scenario files:

| Outcome | Entry in the reconciled delta | The file |
|---------|-------------------------------|----------|
| Shipped | Kept as listed | Stays as the promotion PR left it |
| Deferred | Dropped | The canonization PR restores it from the recorded base text, or deletes it if the change added it |
| Partly shipped | Carries `New text:` with the base text plus the shipped scenarios | The canonization PR writes that text |

The shaping item a deferral creates starts from the file at the promotion PR's merge commit.

**Check before you restore, delete or rewrite a file.** If a check fails at canonization, stop, and the maintainer reconciles the file.

1. For every such file: it still reads as it did at the merge commit, `git show <merge-sha>:<path>`. If it doesn't, another change has edited it since.
2. For a deferral, or a dropped Ratified change: the recorded base text equals the file at the merge commit's first parent, and a file you would delete is absent there. Otherwise the base is stale, and putting it back would undo another change's revision.

**Dropping a Ratified change** undoes its app-local edits in the drop PR, since the promotion PR made them on the default branch. For each file the ratified deltas list:

1. Run both checks above.
2. If they pass, restore a revised file from its recorded base text, or delete a file the change added.
3. If one fails, don't restore or delete that file. The maintainer reconciles it. When another change has edited it since, that means removing only the dropped change's edits and keeping the later ones.

A change dropped before its promotion PR merged made no app-local edits on the default branch.

## A change's stories and scenarios

A change carries its own stories and scenarios until it is canonized. The feature root keeps only those of shipped behavior, so anyone reading `scenarios/` there reads only what the product does.

For example, the `shared-calendars` feature root has one story and one scenario file. The change `invite-expiry` adds a story and a scenario file. The change `decline-with-note` adds a story and revises the existing scenario file:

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

`decline-with-note`'s delta lists `scenarios/invitation-responses.feature` under `MODIFIED`, with the shipped file as its base text. The shipped version stays at the feature root until canonization, when the revised file replaces it and the added story moves there. The archived change keeps its PRD, TRD and deltas, and any story or scenario file that did not move.

### Reconciling at canonization

Canonization accounts for each story and platform-level scenario file, as it does for each requirement, and writes the outcome into the reconciled deltas ([canonization.md](canonization.md#1-coverage-check)). "Carries text" below means `Text:` for an added file and `New text:` for a revised one.

| Outcome | Entry in the reconciled delta | At the feature root | The change's own file |
|---------|-------------------------------|---------------------|-----------------------|
| Shipped | Kept as listed | The change's file | Moves to the feature root |
| Changed | Carries the approved file as text | Written from that text | Stays in the archived change |
| Rebased | `Base text:` is the file as it now stands at the feature root; `New text:` is the change's revision applied on top of it | Written from `New text:` | Stays in the archived change |
| Partly shipped | Carries only the shipped scenarios as text | Written from that text | Stays in the archived change, for the shaping item |
| Deferred | Dropped | Unchanged | Stays in the archived change; the shaping item starts from a copy |

- **A platform-level scenario file is one whole-file unit**, whatever its scenarios' outcomes. If every scenario in it is deferred, the file is deferred. If only some are, it is partly shipped.
- **Never move the change's own file when its entry carries text.** That would publish the expectation that did not ship.
- **Rebase** a revised file that fails the base check because its feature-root version drifted, usually when another change canonized an edit to it. The maintainer confirms any change in meaning.
- **Split a story the same way** when only some of its acceptance criteria shipped.
- **A split file that also changed or was rebased** carries a single text with all of it.
- **App-local scenario files** follow [their own table](#app-local-scenario-files).

**`DOCUMENT` entries** are reconciled like a changed unit, with the maintainer's approval:

1. Rewrite any description, summary or Facets row that describes deferred behavior, so it describes only what shipped.
2. Remove links to deferred facet specs, stories and scenarios.
3. If every unit of a new facet spec is deferred, don't write the facet. Leave its delta out of the reconciled deltas; it stays in the archived change.
4. Resolve every relative link in the text against the bundle as it will be after canonization. Include `./` forms and the target of each reference-style link definition. If a link does not resolve, stop.

A link to an existing document the change leaves alone resolves. A link to a deferred facet spec, story or scenario does not, nor does one to a file the change removes or to an app-local scenario file the deferral deletes. The first-version fixture, `tests/fixtures/first-version/`, defers a whole facet this way.

## Overlap check

The overlap check finds concurrent changes that target the same spec units, so the maintainer can sequence or combine them before either is ratified.

**When:** when a change's promotion PR is prepared, and again just before it merges. The design-level open-questions check runs at the same two points ([ratification.md](ratification.md#1-prepare-the-promotion-pr)).

**Compare** the change's deltas with every other change that has not been canonized and touches a feature the deltas touch. For each such feature, read:

- its ratified and shipped changes, in `features/{feature}/changes/`;
- its changes in `shaping/{feature}--*/`;
- its open promotion PRs;
- any change to another feature whose feature-qualified deltas target it.

Compare units by feature and ID: `FR-01` in `shared-calendars` and `FR-01` in `calendar-links` are two units. Compare changes by feature and name: `calendar-links/link-expiry` and `shared-calendars/link-expiry` are two changes.

**Report every unit that:**

- another change also modifies or removes;
- another change adds with the same ID, even when the two units mean different things;
- is added with an ID the receiving feature's spec or change archive already uses;
- is a whole-file unit, or an app-local scenario path, that another change also touches.

Report to the maintainer in the promotion PR, with this table or one line saying that no overlap was found:

```markdown
| Unit | This change | Other change | Other change's state |
|------|-------------|--------------|----------------------|
| FR-03 | modifies | invite-expiry modifies | Ratified |
| FR-12 | adds "Decline notes" | invite-expiry adds "Invitation expiry" | Ratified |
```

**Resolve:** the maintainer either orders the changes, so the later one is rebased at its canonization, or combines them into one change. When two changes add the same ID, one of them is always renumbered before its promotion PR merges.

## Base check

The base check finds drift between a delta's base text and the current feature spec, so the delta can be rebased before canonization overwrites anything.

**When:** at canonization, before the deltas are applied, and again just before the canonization PR merges, against the latest feature spec on the default branch.

**Check** each delta entry against the feature it targets: the change's own feature, or the feature a feature-qualified delta names.

| Entry | Passes when |
|-------|-------------|
| `MODIFIED` or `REMOVED` unit | The recorded base text matches the unit in the feature spec, ignoring trailing whitespace |
| `MODIFIED` or `REMOVED` whole-file unit | The base text matches the file at the feature root |
| `DOCUMENT` that writes a document | The document does not exist yet |
| `DOCUMENT` that rewrites a document | The document matches the base text |
| `ADDED` unit | No unit in the target feature's spec has its ID, unless the same change removes that ID from that feature ([a move](#moving-a-unit)). Its `Section:` anchor matches one heading, or is a plain title that matches none ([Format](#format)). |
| `ADDED` whole-file unit | No file exists at its path at the feature root |

With every delta applied, each ID must also appear once across the feature's spec documents. Two entries that add the same free ID, in different facets or the same one, fail. A move leaves exactly one copy.

**When an entry fails**, apply nothing until it is fixed. Rebase an entry whose base text has drifted. Renumber an `ADDED` ID that is now taken, with the PRD's references to it. Stop for anything else.

**Rebase** a drifted entry ([whole files](#reconciling-at-canonization) work the same way):

1. Write the change's edit again on top of the unit as it now stands, so the result keeps both the other change's edits and this one's.
2. Get the maintainer to confirm any change in meaning.
3. Apply the rebased text at canonization. The archive keeps the deltas as they were ratified.
4. Record the rebase in the Canonized log entry.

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

**1. The first promotion PR orders the changes.** The overlap check for `invite-expiry` reports `FR-03` (both modify) and `FR-12` (both add). The maintainer rules that `invite-expiry` goes first and `decline-with-note` renumbers its unit. `invite-expiry` is ratified.

**2. The second promotion PR still overlaps.** `decline-with-note` now adds `FR-13 Decline notes`. The check still reports `FR-03`; the PR records the maintainer's ordering and merges. Both ratified deltas hold the same base text for `FR-03`: the two sentences above.

**3. `invite-expiry` ships and is canonized first.** Its base check passes, so `FR-03` now ends with "An expired invitation cannot be accepted."

**4. `decline-with-note` must be rebased.** Its base check fails on `FR-03`, because the recorded base text lacks that sentence. Applying the delta as ratified would silently drop it. The rebased unit keeps both edits:

```markdown
### FR-03 Invitation responses

An invitee can accept or decline an invitation, and can add a note when declining. An accepted invitation adds the event to the invitee's calendar. An expired invitation cannot be accepted.
```

The maintainer confirms the meaning is unchanged, the base check passes on the rebased delta, and canonization applies it. The archive `changes/archive/2026-12-15-decline-with-note/` keeps the delta as ratified, and the Canonized log entry records the rebase.

The skill's test fixture, `tests/fixtures/two-canonizations/`, runs exactly these two canonizations.

## Shipping and canonization

A ratified change stays in `changes/{change}/` until it ships and is canonized. [canonization.md](canonization.md) owns both: the ship signal, the Shipped entry, and the steps that account for the change, apply its deltas and archive it. Apply no delta to the feature spec outside that workflow.

## Changing a ratified change

A ratified change records an approval, so a change in its meaning needs one too:

1. Draft the revision in `shaping/{feature}--{change}/`.
2. With the maintainer's approval, open a promotion PR for it.
3. Its destination, `changes/{change}/`, already exists, so stop the promotion. The maintainer decides how the revision lands.

Edits that don't change meaning (typos, links, clarifications) may go in directly.
