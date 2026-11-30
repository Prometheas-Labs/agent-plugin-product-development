# Modernization

Load this reference when a project has specs written with version 0.1.0 of this skill. In 0.1.0, each feature was a folder, `docs/product/features/{feature}/`, holding one PRD and one TRD edited in place, each with a status field and a changelog table, beside its stories and scenarios. Implementation plans and design documents were committed under `docs/plans/`. Modernization converts that folder into a feature bundle ([feature-bundles.md](feature-bundles.md)), separating shipped behavior, approved unbuilt work and drafts. Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md); "feature folder" here means the 0.1.0 layout, never a feature bundle.

A codebase with no specs at all is a retrofit, not a modernization: see [retrofit.md](retrofit.md).

## How it runs

Convert one feature folder at a time, in one pull request per folder, the modernization PR. The agent drafts each step and the maintainer decides: the maintainer rules on every mismatch between the documents and the code, and approves every retirement. Nothing is converted automatically. Opening the modernization PR waits for the maintainer's approval, like every write to GitHub (`SKILL.md`, GitHub Writes), and the maintainer merges it.

Until the last folder is converted, the folders still in the 0.1.0 layout fail the profile checks, because their documents have no front matter, and the open-questions checks, because their question tables use the 0.1.0 columns. Each modernization PR therefore regenerates indexes and runs the checks with one `--pending` for each feature folder still in the 0.1.0 layout other than the one it converts; `--pending {unconverted}` in the commands below stands for that list. The commands skip only the feature folders they name and check everything else, the features converted earlier included. The gates run the same way meanwhile ([While modernization is in progress](open-questions.md#while-modernization-is-in-progress)). After the last conversion nothing is pending, and the whole bundle is checked ([Finishing the modernization PR](#finishing-the-modernization-pr)).

Before step 1:

- **Set up the bundle.** If `docs/product/` lacks the 0.2.0 scaffold, run `"<skill-dir>/scripts/init.sh" .` from the project root; it never overwrites. The constitution and vision gain front matter as [okf-profile.md](okf-profile.md#front-matter) describes; a 0.1.0 vision is split as [product-vision.md](product-vision.md#splitting-an-existing-vision) describes, in its own PR.
- **Reconcile `docs/product/AGENTS.md` and `docs/product/README.md`.** 0.1.0 installed both, so `scripts/init.sh` skips them, and it never overwrites them: their 0.1.0 instructions still send a new PRD to the feature folder and say to edit PRDs and TRDs in place with a changelog. Rewrite each from the current template, `templates/AGENTS.md.tmpl` and `templates/README.md.tmpl`, keeping the project's own guidance, such as conventions or notes added after setup. Do this in the first modernization PR, or in a PR of its own before it.
- **Gather the folder's material:** its `PRD.md`, `TRD.md`, `stories/` and `scenarios/`; surface-specific scenarios under `apps/{surface}/docs/features/{feature}/scenarios/`; plans and design documents under `docs/plans/` that concern the feature; decision ledgers from spikes; engineering notes; and the code, its tests and release history, which show what shipped.
- **Account for each requirement** in the original documents, with evidence from the code, tests or releases: shipped as written, shipped but different from the documents (a mismatch, step 3), or never shipped (step 4). Ask the maintainer where the evidence is thin. The accounting goes in the modernization PR's body.

If nothing in the folder shipped, it stays unconverted: leave it as it is, named with `--pending` in every check, until the maintainer rules where its originals are preserved. There is no feature spec to derive and no bundle to archive into, because a feature bundle exists only from its first ratified change ([feature-bundles.md](feature-bundles.md#feature-bundle-layout)), so step 1's archive and step 4's `x-amends` and archive links have nothing to point at. Nothing retires or rewrites its originals: they are kept byte for byte, like every folder's. Once the maintainer has ruled, the folder's requirements go through shaping as the feature's first change ([changes-and-deltas.md](changes-and-deltas.md#naming)): a shaping document with no `x-amends`, and deltas with no existing spec as their base, each writing its facet spec from a `DOCUMENT` entry ([changes-and-deltas.md](changes-and-deltas.md#deltas)). Until then the whole-bundle check cannot pass, so the PR body lists the folder as an open decision.

## The seven steps

### 1. Archive the originals

The original PRD and TRD move byte for byte to `features/{feature}/changes/archive/YYYY-MM-DD-initial/`, where they serve as the feature's first change. The date is the original documents' created date, from the PRD's `**Created:**` header. 0.1.0 did not require that header; without it, use the date of the changelog's initial row, the one that records the initial version, else the date of the commit that created the PRD: `git log --diff-filter=A --follow --format=%as -- docs/product/features/{feature}/PRD.md | tail -1`. Move them with `git mv` and change nothing in them: their status fields, changelog tables and wording stay as written, as the record of what was approved under 0.1.0.

They get no OKF front matter, so under OKF v0.3 they are not concepts, and the profile's `type` and `status` checks skip them. The profile skips only these two files: a `PRD.md` or `TRD.md` with no front matter directly in a dated `-initial` archive that has no `deltas/`, when the feature log's Modernized entry links that archive. It checks anything else there as usual, and a PRD in a canonized change's archive too ([okf-profile.md](okf-profile.md#files-in-the-bundle)). The archive's generated `index.md` lists them as archived originals, and a feature-log entry records the move: the Modernized entry (step 5).

Confirm each archived file is unchanged by comparing it with the original at the modernization PR's base: `git show <base>:docs/product/features/{feature}/PRD.md | cmp - <archived PRD>`.

### 2. Derive the feature spec from what shipped

Write the spec overview and facet specs from the code and the original documents, covering shipped behavior only. The code says what shipped; the original documents give the intent, the words and the IDs. Use the templates in `templates/documents/` and write in durable tense ([feature-bundles.md](feature-bundles.md#durable-tense)). The overview is complete from the start, not metadata-only, because its behavior has shipped. Start `log.md` from `templates/documents/feature-log.md.tmpl`.

Each spec unit gets a stable ID. Keep the original document's ID for each requirement you carry into the spec, so `FR-1` in the archived PRD is `FR-1` in the facet spec. A unit with no original ID takes the next free number for its prefix, checked against the archived originals too: an ID they use is never reused ([feature-bundles.md](feature-bundles.md#spec-units)).

Stories and scenarios move to the feature root with what shipped, and no more. A story gains front matter (`type: story`, `status: stable`) and loses its 0.1.0 `**Status:**` line. Each mismatch ruling applies to stories and scenarios as it does to the spec unit (step 3), so no story or scenario at the feature root asserts behavior that never shipped, such as a lead time the code doesn't use. A story or scenario file that shipped in full and agrees with the code moves unchanged, apart from a story's front matter and status line.

A story or scenario file that shipped only in part is split, as canonization splits one ([changes-and-deltas.md](changes-and-deltas.md#deferred-stories-and-scenarios)): the feature root gets the shipped scenarios, or the story with its shipped acceptance criteria, and the change in step 4 gets the file at the same path with the deferred scenarios or deferred acceptance criteria added back. A file in which nothing shipped goes to that change whole.

Surface-specific scenarios keep their app path, `apps/{surface}/docs/features/{feature}/scenarios/`. The rulings apply to them too, and deferred scenarios leave the file, which keeps only what shipped. The change accounts for each such file in its delta's `## App-local scenario files` section, with the file as the modernization PR leaves it as base text ([changes-and-deltas.md](changes-and-deltas.md#app-local-scenario-files)), and its shaping document quotes the deferred scenarios, so its promotion PR writes them back.

Behavior in the code that no original document describes is not part of this conversion: code alone never admits a spec, so it enters through `shaping/` or `ideas/` (`SKILL.md`, Stages).

### 3. Rule on each mismatch

Wherever the spec and the code disagree, the maintainer decides which is right. Present each mismatch with what the original document says, what the code does, and the evidence for each. A ruling covers every statement of the behavior: the spec unit, and every story and scenario that asserts it.

- **The code is right:** the feature spec, stories and scenarios state what the code does.
- **The document is right:** the code never shipped the intended behavior. The feature spec, stories and scenarios still state what shipped, and the intended behavior is unbuilt work: step 4 carries it as a modification of that spec unit and of each story and scenario file that asserts it.

Each ruling becomes a feature-log entry, a Decision entry with the mismatch, the ruling, its reason and who ruled. A consequential one also becomes an ADR: a decision that is hard to reverse, surprising and the result of a real trade-off ([tech-decisions.md](tech-decisions.md)). ADRs live outside `docs/product/`, and the log entry links the ADR.

### 4. Carry the unbuilt work forward

Requirements that never shipped become one change in `shaping/`, with deltas against the new spec: `shaping/{feature}--{change}/`, named for what the change delivers. Its shaping document carries `x-amends: {feature}`, quotes each carried-forward requirement as written, links the archived originals and holds the provenance record ([changes-and-deltas.md](changes-and-deltas.md#provenance)). A carried-forward requirement keeps its original ID in the archive as provenance; the change's delta adds it with the next free ID, as canonization does for a deferred addition ([canonization.md](canonization.md#1-coverage-check)). A ruling that the document was right becomes a `MODIFIED` entry, with the shipped unit as its base text.

List every story and scenario file the change carries in its delta, as the delta contract requires ([changes-and-deltas.md](changes-and-deltas.md#format)): `MODIFIED`, with the feature-root file as base text, for a file split in step 2 or revised by a ruling that the document was right; `ADDED` for a file that is not at the feature root. Each sits in the change's `stories/` or `scenarios/` at its feature-root path, so canonization moves it there once it ships.

Approval under 0.1.0 doesn't carry over: the change reaches `features/{feature}/changes/` only through its own promotion PR, after its PRD, TRD, stories and scenarios are drafted and approved like any other change. A 0.1.0 PRD still marked as a draft, never approved, is handled the same way.

Live open questions in the original documents move to the shaping document they now concern, or to the register, `docs/product/open-questions.md` ([open-questions.md](open-questions.md)), with a blocking level and a resolution method. Each takes the next number in its new home and names the original it came from. Rebase every inbound link to a moved question, such as a story's `../PRD.md#oq-1`, to the question's new home, then regenerate the open-questions index, with the same `--pending` as the profile check:

```bash
python3 "<skill-dir>/scripts/open-questions.py" index --pending {unconverted} docs/product
```

Never name the folder being converted, or one converted earlier, with `--pending`: both scripts refuse a folder that is not in the 0.1.0 layout. The script doesn't validate the question tables of the pending folders, since they hold 0.1.0 tables, but a valid row there counts, indexed and seen by `blocking`. Rows in tables still in the 0.1.0 format are skipped, so the maintainer reads those tables directly before accepting a gate pass ([While modernization is in progress](open-questions.md#while-modernization-is-in-progress)). Every other table is validated, so an error in a feature converted earlier still fails the command. It checks question links everywhere except between pending folders: links into them, and their links out to the rest of the bundle.

`open-questions.py` doesn't follow the question links inside the archived originals, the PRD and TRD that the profile checks skip, identified the same way. They are history, and history never blocks a live check: a link in them that breaks once they are archived, such as a relative link to a question in another folder, never fails a check, and you don't edit them to fix it. A live document's link into the archive is checked like any other.

### 5. Convert the history

Changelog rows become `log.md` entries, one entry for each row of each changelog table, under the row's date. The feature log runs oldest first, while 0.1.0 changelogs ran newest first, so reverse the order. Each entry names the row's change, the document whose changelog held it, linked in the archive, and its rationale as the reason; leave the reason out when the rationale was blank or a dash:

```markdown
## 2026-05-11

- **Recorded in 0.1.0:** Added FR-3: no reminders for declined events
  - Document: PRD changelog, [archived](changes/archive/2026-04-20-initial/PRD.md)
  - Reason: Members who declined an event were still reminded, and some turned reminders off altogether.
```

Decision-ledger files become ADRs, for consequential decisions, or feature-log entries, for the rest. Each ledger then retires under step 7.

Market and positioning details go to research notes in `docs/product/research/`, as [product-vision.md](product-vision.md#market-context-research-note) describes: segments, competitors, survey results, positioning claims. Name each note for when its evidence was gathered and record in it where the detail came from. The archived originals keep the detail as written; the feature spec and the shaping document don't repeat it.

Finish the log with a Modernized entry, dated the day of the modernization PR. It records the move to the archive, linking it, what the feature spec covers, the change that carries the unbuilt work, where each live open question moved, the research notes written, each retired artifact with where its content went and the maintainer's approval, and the modernization PR. Put each mismatch ruling's Decision entry under the same date, before it.

### 6. Move plans out

Committed implementation plans leave the repository. Anything durable in them goes to the feature spec, an ADR or the log first: a decision and its reason, a finding that explains shipped behavior, or why a requirement waits. Task lists, file lists and step-by-step instructions are not durable; Git history keeps them. Design documents under `docs/plans/` go the same way, their durable content to the shaping document, an ADR or the log. From here on, execution plans stay out of Git (`SKILL.md`, Implementation).

### 7. Retire artifacts with approval

The maintainer approves each retirement. A document describing shipped behavior retires only once its content is in the feature spec. A plan or design document retires once its content is in a shaping document, an ADR or the log. Retiring an artifact deletes it in the modernization PR; Git keeps its content. List each retirement in the PR body for the maintainer to approve, and record it in the Modernized entry. The archived originals are not retired: they are the feature's first change.

Engineering references found along the way, such as architecture contracts, vendor notes and implementation notes, stay outside `docs/product/`. Move them to the project's engineering documentation if they sit inside it; a spec or TRD links them as external links.

## Finishing the modernization PR

Regenerate the indexes and check the conversion from the project root: the profile check, the pinned upstream validator, downloaded as [okf-profile.md](okf-profile.md#checks) shows, and the open-questions check ([open-questions.md](open-questions.md)):

```bash
python3 "<skill-dir>/scripts/okf-profile.py" index --pending {unconverted} docs/product
python3 "<skill-dir>/scripts/okf-profile.py" check --pending {unconverted} docs/product
python3 /tmp/okf-validate.py docs/product
python3 "<skill-dir>/scripts/open-questions.py" check --pending {unconverted} docs/product
```

The commands skip only the pending folders and name each one they skip. They check `features/{feature}/`, the features converted earlier and everything outside the feature directories, such as `shaping/`, `research/` and the files directly in `features/`, in full. Index generation skips the same folders, so it writes no `index.md` into a folder not yet converted, which is left byte for byte as it was; the index of `features/` still lists it. Folders not yet converted still fail the checks run without `--pending`, the profile check on their missing front matter and the open-questions check on their 0.1.0 tables, so a modernization PR does not run them that way while any remain. The validator passes with them: it only warns that a file without front matter is not a concept.

After the last conversion, run the whole-bundle commands, with nothing left pending: index generation, the profile check and the open-questions check without `--pending`, and the validator again. From then on CI runs the checks on the whole bundle.

```bash
python3 "<skill-dir>/scripts/okf-profile.py" index docs/product
python3 "<skill-dir>/scripts/okf-profile.py" check docs/product
python3 /tmp/okf-validate.py docs/product
python3 "<skill-dir>/scripts/open-questions.py" check docs/product
```

Before asking the maintainer to merge, confirm:

- the original PRD and TRD sit in the archive, byte-identical;
- the feature spec covers only shipped behavior, and each story and scenario at the feature root states only what shipped, with the rulings applied;
- each requirement that never shipped is in the change in `shaping/`, and each story and scenario file it carries is listed in its delta;
- each live open question has moved, and every link to it resolves;
- each market detail is in a research note;
- the log carries every changelog row and every mismatch ruling;
- no plan remains;
- every concept's OKF `type` and `status` match its path, and the profile and open-questions checks pass with the remaining 0.1.0 folders pending, or the whole-bundle checks after the last conversion.

The PR body holds the accounting, each mismatch with the maintainer's ruling, and each retirement with the maintainer's approval. When the project tracks changes on a board, the change carried forward gets an item in Shaping after the modernization PR merges, which puts its shaping directory on the default branch, and only once the maintainer approves the board write ([board-mapping.md](board-mapping.md#board-moves); `SKILL.md`, GitHub Writes).

## Worked example

The `event-reminders` feature of a shared-calendar product reminds members before events on a calendar they share. Under 0.1.0 its folder holds a PRD and a TRD, both `**Status:** Implemented` and created 2026-04-20, each with a two-row changelog; story `US-001`; and `scenarios/event-reminders.feature`. `docs/plans/2026-04-22-event-reminders.md` is the committed implementation plan. `docs/product/AGENTS.md` and `README.md` are as 0.1.0 installed them, with the project's own conventions added; setup rewrites them from the current templates and keeps those conventions. A second 0.1.0 folder, `features/calendar-sharing/`, waits for its own modernization PR; this PR's checks name it with `--pending`, and its PRD has no `**Created:**` header, so its archive will take the date of its changelog's initial row, 2026-03-02. The event-reminders PRD lists four requirements:

| ID | Requirement | What the code does |
|----|-------------|--------------------|
| FR-1 | A push notification before each event | Shipped |
| FR-2 | The reminder arrives 30 minutes before the event starts | Sends it 10 minutes before |
| FR-3 | No reminder for a declined event | Shipped |
| FR-4 | SMS for members without the app | Never shipped |

Its Problem section also cites a March 2026 survey and says competing shared-calendar apps remind only the event's creator.

**1. Archive.** The PRD and TRD move unchanged to `features/event-reminders/changes/archive/2026-04-20-initial/`.

**2. Derive.** `event-reminders-spec.md` and the facet spec `reminders.md` state FR-1, FR-2 and FR-3, with their original IDs. `US-001` and `scenarios/event-reminders.feature` both assert the 30-minute lead time, and both hold an SMS item that never shipped: an unchecked acceptance criterion and a scenario. They reach the feature root with the FR-2 ruling applied and the SMS items split off to the change in step 4. Nothing about SMS reaches the feature spec.

**3. Rule.** FR-2 is a mismatch. The plan records a usability test in which five of six testers had forgotten a reminder that arrived 30 minutes ahead. The maintainer rules the code right, and FR-2 reads "The reminder arrives 10 minutes before the event starts." The ruling applies to `US-001`'s criterion and the lead-time scenario, which state 10 minutes and 13:50. The ruling is a Decision entry; it is not consequential, so no ADR.

**4. Carry forward.** FR-4 starts `shaping/event-reminders--sms-reminders/`: a shaping document that quotes FR-4 and the PRD's privacy note, a draft delta that adds the requirement as FR-5, since FR-4 stays with the archive, and the split `US-001` and scenario file, each with its SMS item added back and listed in the delta as a `MODIFIED` whole-file unit. The PRD's open question on SMS consent, OQ-1, moves to the shaping document's Open Questions table, and the link to it from `US-001`'s SMS criterion is rebased from `../PRD.md#oq-1` to `../sms-reminders.md#oq-1`. The TRD's link to the question, `PRD.md#oq-1`, still resolves in the archive. `calendar-sharing`'s PRD keeps its 0.1.0 Open Questions table; the open-questions commands skip it, named with `--pending`. The change is not ratified; it needs its own promotion PR.

**5. Convert.** The four changelog rows become four Recorded in 0.1.0 entries under 2026-04-20 and 2026-05-11. The survey and the competitor detail go to `research/2026-03-16-reminder-survey.md`.

**6. Move plans out.** The plan's lead-time finding is already the ruling's reason, and its note that the SMS provider contract was never signed goes to the shaping document.

**7. Retire.** The maintainer approves retiring the plan, and the modernization PR, #160, deletes it. The log ends:

```markdown
## 2026-12-02

- **Decision:** FR-2 reminder lead time
  - Mismatch: The original PRD says the reminder arrives 30 minutes before the event starts; the shipped code sends it 10 minutes before.
  - Ruling: The code is right. FR-2, `US-001` and the lead-time scenario state the 10-minute lead time.
  - Reason: In a usability test on 2026-04-28, five of six testers had forgotten a reminder that arrived 30 minutes ahead by the time the event started.
  - Ruled by: the maintainer, in modernization PR #160
- **Modernized:** event-reminders
  - Archive: [2026-04-20-initial](changes/archive/2026-04-20-initial/), the original PRD and TRD, byte for byte and without front matter
  - Feature spec: FR-1, FR-2 and FR-3 in `reminders.md`, derived from the shipped code and the original documents; `stories/US-001-get-reminded.md` and `scenarios/event-reminders.feature` at the feature root, with the FR-2 ruling applied and without the SMS criterion and scenario
  - Carried forward: FR-4, SMS reminders, never shipped, with the SMS criterion of `US-001` and the SMS scenario. It starts the change `shaping/event-reminders--sms-reminders/`; its approval under 0.1.0 does not carry over.
  - Open questions: the PRD's OQ-1, on SMS consent, moved to the shaping document as its OQ-1; the link from `US-001` was rebased
  - Research: the March 2026 survey and the comparison with competing apps went to `research/2026-03-16-reminder-survey.md`
  - Retired: `docs/plans/2026-04-22-event-reminders.md`, once its lead-time finding was in the FR-2 decision and its SMS note in the shaping document. The maintainer approved the retirement in modernization PR #160.
  - Links: modernization PR #160
```

The skill's test fixture, `tests/fixtures/modernization/`, holds this example before and after, and `tests/modernization.bats` checks the result.
