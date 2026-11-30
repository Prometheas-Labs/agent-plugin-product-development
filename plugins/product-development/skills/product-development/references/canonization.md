# Canonization

Load this reference when a ratified change's ship signal fires, or when a Shipped change is due for canonization. It is the workflow that keeps a feature spec true once its changes ship: recording the ship signal, then five steps that make the shipped change part of the feature spec. The change and delta contract it consumes, including the delta format, base text, the base check rules and deferred files, is in [changes-and-deltas.md](changes-and-deltas.md); the bundle layout and log format are in [feature-bundles.md](feature-bundles.md). Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

This is a workflow, not a stage. The change stays in `features/{feature}/changes/{change}/` from ratification until step 4 archives it.

Implementation is not part of it. The handoff ([implementation-handoff.md](implementation-handoff.md)) gives the ratified change to the implementation workflow, `delivery-engineering` or the project's own, and that workflow owns everything from planning to merge, including the file and test evidence for each requirement. Canonization starts when the ship signal fires.

## The ship signal

Each project names its ship signal: the event that makes a change live, such as the implementation PR merging, a release, or a feature flag reaching everyone. Before it fires, whoever fires it runs the Release Check (`SKILL.md`, Release Check).

When it fires, record a Shipped entry in the feature log, `features/{feature}/log.md`, with the signal and a link to its evidence. The entry is how a reader tells a Shipped change from a Ratified one, since both sit in `changes/{change}/`, so the state survives a restart: an agent that picks the work up later reads the log, not a chat. Land it on the default branch when the signal fires, before canonization starts, in a commit or PR of its own, with the maintainer's approval, as for any write to GitHub. Until it lands, the repository and the board still record the change as Ratified ([board-mapping.md](board-mapping.md)). If the feature log already has a Shipped entry for the change, reuse it: canonization resumed after a restart never records the signal twice.

```markdown
## 2027-03-01

- **Shipped:** working-hours
  - Change: working-hours
  - Ship signal: release 4.4 reached all users.
  - Evidence: [release 4.4](https://example.com/releases/4.4), which includes implementation PR #148
```

Link evidence that outlives canonization: a release, a merged implementation PR, a flag change record. Once the entry lands, the change is Shipped, and canonization is due. Several Shipped changes to one feature are canonized one at a time. Changes the overlap check reported are canonized in the order the maintainer recorded for them at the overlap check, in the later change's promotion PR ([changes-and-deltas.md](changes-and-deltas.md#overlap-check)); other changes, in ship order. Check the recorded order as soon as either of the overlapping changes ships. If a change ships while a change ordered before it is still Ratified, ask the maintainer before canonizing the one that shipped. If the recorded order otherwise conflicts with the order the changes actually shipped, for example when both ship in one release or the rollout order changed, ask the maintainer which order to use before canonizing either. Record the answer in the canonization PR's body.

## The five steps

Canonization starts once the Shipped entry is on the default branch. The agent drafts each step and the maintainer decides. Work on a branch for the canonization PR; nothing is applied to the default branch until that PR merges.

### 1. Coverage check

Account for each item in the change as shipped, changed or deferred:

- each spec unit in its deltas: the `ADDED`, `MODIFIED` and `REMOVED` entries;
- each story file;
- each scenario in each scenario file, with its own outcome. The scenarios' outcomes decide the file's entry: if every scenario in the file is deferred, the reconciled deltas drop its entry and the file stays in the archived change ([changes-and-deltas.md](changes-and-deltas.md#deferred-stories-and-scenarios)). Otherwise the file is still applied as one whole-file unit, its entry carrying only the shipped scenarios, as the text they reconcile to;
- each `DOCUMENT` entry;
- each app-local scenario file the deltas list.

Base the accounting on the evidence the Shipped entry links and on what the implementation workflow reports. Cite that evidence; don't redo the implementation workflow's own checks. Propose the accounting to the maintainer as a table:

```markdown
| Item | Outcome | Evidence or reason |
|------|---------|--------------------|
| FR-03 | changed | Ships as outside working hours, not as busy (implementation PR #148) |
| FR-04 | deferred | Not in release 4.4 |
```

- **Shipped:** the item went live as ratified.
- **Changed:** it went live with a different meaning. A change in meaning needs the maintainer's approval of the text that shipped. An edit that keeps the meaning, such as clearer wording, is not a change.
- **Deferred:** it did not go live. Each deferred item becomes a shaping item: a shaping document in `shaping/{feature}--{change}/`, with `x-amends: {feature}`, that starts from copies of the deferred text and files and links the archived change. Name the new change for what it delivers. It is shaped, ratified and canonized like any other change; nothing in it is ratified yet. A deferred spec unit keeps its ID in the archive as provenance, and IDs are never reused ([feature-bundles.md](feature-bundles.md#spec-units)): when the follow-up change's delta is drafted, it assigns the next free ID to a deferred addition. A deferred modification or removal keeps targeting the existing unit's ID: a deferred revision to `FR-02` still modifies `FR-02`.

Then write the reconciled deltas, the deltas to be applied: deferred units are left out, and changed units carry the approved text. A story or scenario file that is partly shipped, or a whole-file unit that changed in meaning or was rebased, carries its reconciled text in its entry, so canonization writes that text at the feature root instead of moving the ratified file; it, an app-local file and a `DOCUMENT` entry are reconciled as [changes-and-deltas.md](changes-and-deltas.md#deferred-stories-and-scenarios) describes. The ratified deltas stay as they were, for the archive. The reconciled deltas are working copies: the canonization PR shows their effect on the feature spec, its body holds the accounting, and the Canonized log entry records the outcome.

### 2. Base check

Run the base check ([changes-and-deltas.md](changes-and-deltas.md#base-check)) on the reconciled deltas against the current feature spec. Each modified or removed spec unit must still match the base text the delta recorded.

If the feature spec has drifted, usually because another change was canonized after this one was ratified, the delta is rebased first, and the maintainer confirms any change in meaning. Write the rebase into the reconciled deltas only: the rebased entry records the unit as it now stands as its base text, and the change's edit on top of it as its new text. A rebased story or scenario file does the same, with the whole file as both. An `ADDED` ID that is now taken is renumbered.

Run it again against the latest feature spec on the default branch just before the canonization PR merges. If a change was canonized in the meantime, rebase again.

### 3. Apply the reconciled deltas

Apply the reconciled deltas to the feature spec, and move the story and scenario files the reconciled deltas list to the feature root. A whole-file unit whose reconciled entry carries text, because it was split, changed or rebased, is written from that text at the feature root, and the change's own file stays with the change; a deferred file stays with the change. App-local scenario files are restored or rewritten as the contract says; they don't move.

Check the result before going on:

- The feature spec and the feature-root stories and scenarios describe only what shipped, in durable tense ([feature-bundles.md](feature-bundles.md#durable-tense)).
- Each unit ID appears once across the feature's spec documents.
- Every relative link in text the deltas wrote resolves.
- A feature-root scenario that now fails means the implementation and the spec have diverged. Raise it with the maintainer before the PR merges.

A lineage change may empty another feature's bundle; [feature-bundles.md](feature-bundles.md#no-stub-bundles) says when that bundle is deleted and when canonization is refused.

### 4. Archive the change

Move what is left of the change to `changes/archive/YYYY-MM-DD-{change}/`, dated the day of canonization. The ratified deltas keep their payloads: every `Text:`, `New text:` and base text stays as ratified, never the reconciled or rebased text, so the archive shows what the maintainer approved. Deferred story and scenario files stay in the archive, where the shaping item's copies came from. In the archived documents, set OKF `status` from `stable` to `deprecated`, and change no wording.

The move breaks relative links in both directions, so the same PR updates them; a rebased link changes its path, never its label or the text around it:

- **Links into the change** from the rest of the bundle, including the back-links in the target rows of approved deferrals, whose `Deferred from` link points at a question row in the change.
- **Links out of the archived change**, which gain one directory level, including the **Deferred to** links of its deferred rows, which must still reach their open target rows ([open-questions.md](open-questions.md#deferral)).

The open-questions worked example walks both links through this move ([open-questions.md](open-questions.md#worked-example), step 3).

The change is now Canonized. From the project root, regenerate the indexes, then check them, so a link the move broke or a stale index fails here instead of on the default branch:

```bash
python3 "<skill-dir>/scripts/open-questions.py" index --pending {unconverted} docs/product
python3 "<skill-dir>/scripts/okf-profile.py" index --pending {unconverted} docs/product
python3 "<skill-dir>/scripts/open-questions.py" check --pending {unconverted} docs/product
python3 "<skill-dir>/scripts/okf-profile.py" check --pending {unconverted} docs/product
```

`--pending {unconverted}` stands for one `--pending` for each feature folder written with 0.1.0 that awaits modernization, so no command fails on such a folder or writes an index into it ([While modernization is in progress](open-questions.md#while-modernization-is-in-progress)). With no such folder, drop it.

The open-questions index drops the archived change's rows, since the change archive is history, and keeps their open target rows. The generator refuses to run while any question link does not resolve.

### 5. Write the feature-log entry

Append a Canonized entry to the feature log in the [log format](feature-bundles.md#feature-log). Link the archive, which outlives canonization, and record:

- **Outcome:** what was applied: the units added, modified and removed, and the files moved to the feature root;
- **Changed in meaning:** each changed item, what shipped instead, why, and the maintainer's approval;
- **Deferred:** each deferred item and the shaping item it went to;
- **Rebased:** each rebased unit, what it had drifted from, and the maintainer's confirmation;
- **Links:** the canonization PR.

Write "Nothing deferred." in the outcome when nothing was, and leave out a field that has nothing to record. A lineage event, such as a merge that deletes a bundle, also gets a lineage-log entry.

## The canonization PR

One PR canonizes one change. It holds the applied deltas, the moved files, the archived change with its rebased links, the links into it, the shaping items for deferrals, the Canonized log entry and the regenerated OKF and open-questions indexes. Its body holds the coverage table, the base-check result with any rebased unit, and the list of shaping items.

Opening it waits for the maintainer's approval, like every write to GitHub (`SKILL.md`, GitHub Writes). The maintainer confirms any change in meaning, any deferred item and any rebased delta before it merges, and the base check runs again just before the merge. When the project tracks changes on a board, the merge moves the change's item to Canonized ([board-mapping.md](board-mapping.md)).

## Worked example

The `availability` feature of a shared-calendar product lets members see when others are free. Its `free-busy.md` facet spec has `FR-01 Free/busy sharing` and `FR-02 Busy blocks`. Two changes were ratified close together:

- **`tentative-events`** modifies `FR-02` so a tentative event shows as a tentative block.
- **`working-hours`** adds `FR-03 Working hours` ("Others see the time outside those hours as busy"), adds `FR-04 Working hours across time zones`, modifies `FR-02` to show the start and end of the member's working day, and adds `stories/US-002-set-working-hours.md`, `stories/US-003-working-hours-while-travelling.md` and `scenarios/working-hours.feature`. The scenario file has two scenarios: time outside working hours shows as busy, and working hours follow a time-zone change.

The overlap check at `working-hours`' promotion PR reported `FR-02`, and the maintainer ordered `tentative-events` first. `tentative-events` shipped and was canonized on 2027-02-01, so `FR-02` now ends with "A tentative event shows as a tentative block."

**The ship signal.** Release 4.4 reaches all users. A commit to the default branch adds the Shipped entry shown in [The ship signal](#the-ship-signal) to the feature log, linking the release, which includes implementation PR #148. `working-hours` is Shipped and stays in `changes/working-hours/`.

**1. Coverage check.** Implementation PR #148 and the release notes show what went live. The agent proposes, and the maintainer decides:

| Item | Outcome | Evidence or reason |
|------|---------|--------------------|
| FR-02 | shipped | Release 4.4 |
| FR-03 | changed | Time outside working hours shows as outside working hours, apart from busy blocks. Shown as busy, a member looked booked every evening. |
| `scenarios/working-hours.feature`: Time outside working hours shows as busy | changed | Ships with FR-03's approved meaning |
| `stories/US-002-set-working-hours.md` | shipped | Release 4.4 |
| FR-04 | deferred | Not in release 4.4 |
| `stories/US-003-working-hours-while-travelling.md` | deferred | Not in release 4.4 |
| `scenarios/working-hours.feature`: Working hours follow a time-zone change | deferred | Not in release 4.4 |

The maintainer approves the new meaning of `FR-03` and of the first scenario. The reconciled delta carries the approved `FR-03`:

```markdown
### FR-03 Working hours

A member sets the hours of their working day. Others see the time outside those hours as outside working hours, shown apart from busy blocks.
```

The file is partly shipped, so its entry for `scenarios/working-hours.feature`, still one whole-file unit, carries `Text:` with the first scenario only, rewritten to the approved meaning. `FR-04`, `US-003` and the time-zone scenario are left out, and they start the shaping item `shaping/availability--travel-time-zones/`: a shaping document with `x-amends: availability` that quotes `FR-04` and the time-zone scenario, a copy of `US-003`, and a link to the archived change. `FR-04` stays with the archived change as provenance; the follow-up's delta will add the requirement as `FR-05`, the next free ID.

**2. Base check.** It fails on `FR-02`: the recorded base text lacks the sentence `tentative-events` added. Applying the delta as ratified would drop that sentence. The reconciled delta is rebased:

```markdown
### FR-02 Busy blocks

Others see a member's busy times as blocks, without event details, and the start and end of the member's working day. A tentative event shows as a tentative block.
```

The maintainer confirms the meaning is unchanged: both edits stand. The base check passes on the reconciled deltas.

**3. Apply.** `free-busy.md` gains `FR-03` as approved and the rebased `FR-02`. `US-002` moves to `stories/`, and `scenarios/working-hours.feature` is written with its shipped scenario only. Nothing about time zones reaches the feature spec or the feature root.

**4. Archive.** The change moves to `changes/archive/2027-03-08-working-hours/`. Its delta is the ratified one, `FR-03` still reading "as busy" and `FR-04` still listed, with `status: deprecated`. `US-003` and the two-scenario `scenarios/working-hours.feature` stay in the archive. `working-hours` is Canonized.

**5. Log.** The canonization PR, #152, appends:

```markdown
## 2027-03-08

- **Canonized:** working-hours
  - Change: [working-hours](changes/archive/2027-03-08-working-hours/)
  - Outcome: Added FR-03, `stories/US-002-set-working-hours.md` and the first scenario of `scenarios/working-hours.feature`; modified FR-02.
  - Changed in meaning: FR-03 and the first scenario of `scenarios/working-hours.feature`. Time outside working hours shows as outside working hours, apart from busy blocks, instead of as busy: shown as busy, a member looked booked every evening. The maintainer approved the change in the canonization PR.
  - Deferred: FR-04, `stories/US-003-working-hours-while-travelling.md` and the time-zone scenario of `scenarios/working-hours.feature`, which release 4.4 did not include. They start the shaping item `shaping/availability--travel-time-zones/`.
  - Rebased: FR-02 had drifted since ratification, when tentative-events added "A tentative event shows as a tentative block." The rebased FR-02 keeps that sentence and adds the working day. The maintainer confirmed the meaning is unchanged.
  - Links: canonization PR #152
```

The skill's test fixture, `tests/fixtures/canonization/`, runs this example.
