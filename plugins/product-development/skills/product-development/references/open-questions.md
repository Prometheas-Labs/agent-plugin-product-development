# Open Questions

Load this reference when you record, defer, answer or check an open question in any product document, or regenerate the open-questions index. Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

An open question is an unchecked assumption or an undecided choice. It is recorded in the one document it concerns, together with what it blocks and how it will be answered. A question that should stop ratification must look different from one that can wait until after launch, so every question carries a blocking level.

## What each question records

### Blocking level

What the question holds back, and when that is checked:

| Blocking level | Blocks | Checked |
|----------------|--------|---------|
| `design` | Ratification of the change | When the promotion PR is prepared, and again just before it merges |
| `implementation` | Sending the handoff | Before the handoff is sent |
| `release` | The ship decision, or a step in the delivery plan | Before the ship signal fires, by whoever fires it. When merging the implementation PR is the ship signal, the implementation workflow checks before that merge. A step in the delivery plan is checked before the step is executed. |
| `none yet` | Nothing yet | Must be classified before the change's next check |

A check passes when no open question that names its target sits at the checked level or an earlier one, and none is `none yet`. A design-level question that is still open at the handoff fails that check too: the change was ratified with it settled or deferred, so an open one means it was added later and needs a decision before work goes on. An approved deferral satisfies the check.

The checks themselves, and how the maintainer works through the questions they find, belong to the ratification and handoff workflows. This reference defines what they check.

### Resolution method

How the question gets answered:

- `research`: reading, interviews or analysis.
- `spike`: a disposable prototype (`references/idea-discovery-and-spikes.md`).
- `maintainer decision`: the maintainer chooses.
- `measurement after shipping`: data gathered once the change is live.

A question answered by measurement after shipping can't block that same ship decision. It is classified as `none yet`, or as `release` for a later step in the delivery plan. As a `release` question it names only delivery-plan steps, by path and anchor outside any change's documents, never a change, so a product-wide one can't hold the ship it measures.

### What it applies to

Each question names what it blocks, in its Blocks cell:

- `this change`, for a question in a change's own documents (its shaping document, PRD or TRD). It means the change the document belongs to, `{feature}/{change}`, so the meaning survives the move from `shaping/` to `features/` at promotion.
- `this document`, for a document's own questions, such as a question in the delivery plan or a vision companion. Research notes and foundation snapshots are never edited, so they hold no live questions: a question about a research note's evidence goes in the register, or in the change it concerns. The vision has no Open Questions section; questions about the product's direction go in the register. A question scoped to one of a change's documents, by `this document` or by the document's path, also holds that change's checks.
- A change by name, `{feature}/{change}`, or a step in the delivery plan by path and anchor, such as `roadmap.md#invitation-extension`. Separate several targets with commas.

A question that blocks a whole document, by `this document` or by the document's path without an anchor, blocks every step in it: the check on `roadmap.md#broader-rollout` lists the delivery plan's own `this document` questions as well as the questions that name that step.

A document target, a path ending in `.md` or a path and anchor, written plainly or as a link, must resolve: to its file and to the heading or HTML anchor it names. A step's anchor is its heading's anchor as GitHub generates it, so `## Broader rollout` is `#broader-rollout`. Renaming a heading that a Blocks cell names, or moving its document, updates those Blocks cells in the same PR. Otherwise the block would silently clear, so every command refuses to run while a target does not resolve, and `blocking` refuses a target that names a missing document or step.

A product-wide release question blocks only the targets it names. A question about regional sender rules for expiry notices that names `shared-calendars/invite-expiry` holds that change's ship decision and no other.

## Identity

Each question has an ID that is unique within its document, for example `OQ-3`, and its table row starts with an HTML anchor, `<a name="oq-3"></a>`, because a table row creates no link target on its own. Elsewhere it is referred to as `<document path>#oq-3`, as a link. A new question takes the next never-issued number in its document. Answered questions leave the table, so check the document's Git history for the highest number ever issued (`git log --follow -p -- <document>`, which follows it across committed moves), not just the rows that remain. If the document was moved but the move is not yet committed, also check the history of its prior path. Numbers are not reused, so an old link never points at a different question.

When a document moves, links to its questions are updated like any other link in the bundle. The index generator refuses to run while any link to a question anchor does not resolve, which catches the ones that weren't.

## The table

Every document with open questions holds them in one table under an `## Open Questions` heading, with exactly these columns:

```markdown
## Open Questions

| ID | Question | Blocking level | Blocks | Resolution | Deferred to | Approval |
|----|----------|----------------|--------|------------|-------------|----------|
| <a name="oq-1"></a>OQ-1 | Is 14 days the right expiry period for every calendar? | design | this change | maintainer decision | — | — |
```

- **Blocking level** and **Resolution** take the values above.
- **Deferred to** and **Approval** stay `—` until the question is deferred.
- A document with no open questions keeps the heading and the header row, or drops the section.
- A table under an `## Open Questions` heading, a table whose first columns are `ID` and `Question`, or a table with a row carrying a question ID is an open-questions table, and its header must match these columns exactly, so a typo such as `Blocking Level` is refused instead of hiding the table's questions.
- A table counts with or without its outer pipes, as GitHub renders it either way. It ends where GitHub ends it: at a blank line, or at a line that starts a blockquote, heading, list item or code fence.

The PRD and TRD templates in `references/requirements.md` use this table.

## Deferral

Deferring a question means recording it, getting maintainer approval, and naming the target: a shaping item, a later change, or a step in the delivery plan. The question's row records the target in **Deferred to**, as a link to the target's row (`[<label>](<path>#oq-N)`), and the approval in **Approval**: the date as `YYYY-MM-DD`, a comma, and where the approval was given, as a link to the comment or review or as an issue or PR number, such as `2026-11-18, [promotion PR review](https://github.com/example/shared-calendars/pull/12#pullrequestreview-101)`. An approved deferral satisfies the current check.

The target gets its own row that links back to the original: its Question cell ends with `Deferred from [<label>](<path to the original>#oq-N).`. A target that doesn't exist yet is created then, such as a new shaping document or the delivery plan step. A deferral counts only while its target row exists outside the change archive and links back; otherwise every command refuses to run. The target row may itself be deferred onward, but the chain of deferrals must end in a row that is still open. A chain that loops, such as a row deferred to its own anchor or two rows deferred to each other, is refused.

## Homes

- A question about one document stays in that document's open-questions table. Research notes are the exception: a note is immutable, so a question about a note's evidence lives in the register or in the change it concerns, never in the note.
- Product-wide questions go in `docs/product/open-questions.md`, an OKF concept of type `open-questions`. `scripts/init.sh` scaffolds it. A product-wide question names its targets; `this change` has no meaning there.
- That file also carries a generated index of every open or deferred question in `docs/product/`, with its ID, blocking level, targets and link.
- When a question is answered, it leaves its table and drops out of the index at the next regeneration. The answer goes in one place, so it has exactly one home: the change record that holds it, which is the PRD, TRD or delta of the change that settles it. An ADR or a Decision entry in the feature log is the home only when no change record holds it. When a deferred question is answered at its target, the target's row goes, and so does every row deferred to it, directly or through other rows, in the same PR, so no row is left deferred to a removed row. A row whose document is in the change archive stays as history. A retained archive row would then link to a removed row, so the same PR rewrites its **Deferred to** cell: the cell keeps the original destination as plain text and links the answer's home, as in `extend-invitations OQ-1; answered in [<label>](<link to the answer's home>)`.
- Any home can move later. Canonization archives a change's records, and a feature merge can delete a feature bundle, its log and change archive included. Whoever moves a document updates the links into it, the archived row's link included. When a feature merge deletes the answer's home, point the link at the lineage-log entry that records the merge, which names where the content went and the last commit that had it. The same rule holds when the change that settled it is dropped and its PRD deleted: point the link at the lineage-log entry that records the drop.

Questions in the change archive, `features/{feature}/changes/archive/`, are history. So are the foundation snapshots, the approved copies of the vision and the constitution under `docs/product/visions/` and `docs/product/constitutions/`: a snapshot keeps any table it was approved with, and a question there never blocks anything. The index leaves history out and the checks ignore its tables. Links to question anchors in the change archive must still resolve, except in the archived originals that [modernization](modernization.md) keeps byte for byte: their own links are not followed, so history never blocks a live check, while a live document's link into them is checked like any other. Links in a snapshot are never followed or validated, so a snapshot that links to a since-removed question or a renamed heading fails nothing. A live question that a snapshot's table once held lives in the register or the document it now concerns.

## The index generator

`scripts/open-questions.py` reads every product document in `docs/product/` except the reserved files (`index.md`, `log.md`, `README.md`, `AGENTS.md`). It skips the tables in the change archive but checks the question links there, except in the archived originals, identified as the profile identifies them ([okf-profile.md](okf-profile.md#files-in-the-bundle)). It skips the foundation snapshots entirely: no command reads their tables or follows their links.

While a project is being modernized, every command takes `--pending` for the feature folders not yet converted ([While modernization is in progress](#while-modernization-is-in-progress)).

```bash
# Rewrite the index in docs/product/open-questions.md.
python3 "<skill-dir>/scripts/open-questions.py" index docs/product

# Exit 1 if the index is stale or a table or question link is invalid. Writes nothing; for CI.
python3 "<skill-dir>/scripts/open-questions.py" check docs/product

# List the open questions that hold a target at a check point. Exit 1 if any do.
python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product shared-calendars/invite-expiry --level design
```

Run the commands from the project root. `<skill-dir>` is the directory that holds this skill's `SKILL.md`, wherever the plugin is installed; the script stays there, since `scripts/init.sh` copies no scripts into the project ([okf-profile.md](okf-profile.md#indexes)).

Every command first validates the tables and refuses to continue on any of these: a table with other columns, an ID without its matching anchor, a duplicate ID in one document, an unknown blocking level or resolution method, a deferral whose target is not a link to an open question row that links back, a chain of deferrals that loops, an approval without a real date and a link or issue or PR number for where it was given, `this change` outside a change directory, a question answered by measurement after shipping that blocks ratification or the handoff, or that is release-level and names anything but a delivery-plan step, a Blocks target that names a document or a step that does not resolve, and a link to a question anchor that does not resolve, in any document. Links may be inline, with or without a title (`[OQ-2](PRD.md#oq-2 "Expiry decision")`), or reference-style (`[label][ref]` with a `[ref]: path#oq-N` definition).

The index sits between two marker comments in `docs/product/open-questions.md`. Regeneration replaces everything between them, so running it twice changes nothing. The index copies each question's text, with its relative links rewritten to resolve from the register; the generator refuses to run if a link in the index would not resolve, to its file or to the heading or HTML anchor it names. A register without the markers gains an `## Index` section at its end. Regenerate the index in the same PR that adds, defers, answers or moves a question.

## While modernization is in progress

Until the last feature folder written with 0.1.0 is converted ([modernization.md](modernization.md)), the folders still in that layout hold 0.1.0 question tables, which fail every command. Every command, the gates' `blocking` checks included, then runs with one `--pending` for every feature folder still in the 0.1.0 layout:

```bash
python3 "<skill-dir>/scripts/open-questions.py" blocking --pending {unconverted} docs/product {feature}/{change} --level design
```

Every converted folder is still validated: its tables, its question links and its place in the index, so an error there fails the command as it would without `--pending`. In a pending folder, the tables are not validated. A valid row in a pending folder counts: it is indexed, and `blocking` sees it, like a row anywhere else. Rows in a table still in the 0.1.0 format are skipped: no command reads them. A question link from a pending folder to a document outside the pending folders is checked, and so is a link into it from anywhere else. Blocks targets that name a document follow the same rule. The commands refuse, with exit status 2, a `--pending` that names a folder not in the 0.1.0 layout: one with a feature spec overview, `{feature}-spec.md`, or a `changes/` directory, one with no `PRD.md`, or one whose `PRD.md` or `TRD.md` has front matter. `scripts/okf-profile.py` takes the same `--pending` ([okf-profile.md](okf-profile.md#checks)).

The skipped 0.1.0 rows are absent from `blocking`'s output and missing from the generated index, so a pass doesn't cover them, and the triage workflow's listing steps won't show them. Before accepting a pass at ratification, the handoff or the release check, the maintainer reads the original question tables in each pending folder's `PRD.md` and `TRD.md` that are still in the 0.1.0 format directly and triages any question that might hold the target ([open-question-triage.md](open-question-triage.md)); the gate passes only when the check exits 0 and that reading finds none that holds it. After the last conversion, the commands run without `--pending`.

## Worked example

One question on the change `invite-expiry` to the `shared-calendars` feature, from creation through deferral to its answer.

**1. Created.** While the PRD is drafted in `shaping/shared-calendars--invite-expiry/`, the maintainer asks whether an organizer can extend an invitation once it expires. Nobody knows yet, and the answer changes the requirements, so it blocks ratification. The PRD gets a row:

```markdown
| <a name="oq-2"></a>OQ-2 | Can an organizer extend an invitation that has expired? | design | this change | maintainer decision | — | — |
```

`python3 "<skill-dir>/scripts/open-questions.py" index docs/product` adds it to the index as `shaping/shared-calendars--invite-expiry/PRD.md#oq-2`, blocking `shared-calendars/invite-expiry`.

**2. Deferred.** When the promotion PR is prepared, the design-level check lists OQ-2. The maintainer rules that extension is a change of its own and approves the deferral in a review comment on 2026-11-18. The PR creates the shaping document `shaping/shared-calendars--extend-invitations/shaping.md` with the target row:

```markdown
| <a name="oq-1"></a>OQ-1 | Can an organizer extend an invitation that has expired? Deferred from [invite-expiry OQ-2](../shared-calendars--invite-expiry/PRD.md#oq-2). | design | this change | maintainer decision | — | — |
```

and records the deferral on the original:

```markdown
| <a name="oq-2"></a>OQ-2 | Can an organizer extend an invitation that has expired? | design | this change | maintainer decision | [extend-invitations OQ-1](../shared-calendars--extend-invitations/shaping.md#oq-1) | 2026-11-18, [promotion PR review](https://github.com/example/shared-calendars/pull/12#pullrequestreview-101) |
```

The check passes again just before the merge. The promotion PR moves the PRD to `features/shared-calendars/changes/invite-expiry/PRD.md`, so it updates both links: the back-link in the shaping document becomes `../../features/shared-calendars/changes/invite-expiry/PRD.md#oq-2`, and the PRD's link becomes `../../../../shaping/shared-calendars--extend-invitations/shaping.md#oq-1`. Had it missed one, the regeneration in the same PR would have refused to run and named the broken link. The index now lists both rows: the original as deferred, the target as open.

**3. Canonized.** `invite-expiry` ships, and the canonization PR archives it to `features/shared-calendars/changes/archive/2026-12-02-invite-expiry/`. The PRD moves again, so the PR updates both links again: the back-link becomes `../../features/shared-calendars/changes/archive/2026-12-02-invite-expiry/PRD.md#oq-2`, and the archived PRD's link gains a level, `../../../../../shaping/shared-calendars--extend-invitations/shaping.md#oq-1`. The archived PRD keeps OQ-2 as history; the index drops it and keeps the target row, which is still open.

**4. Answered.** Months later the maintainer shapes `extend-invitations` and decides: an organizer can extend an expired invitation once, by 7 days. The answer becomes requirement FR-04 in that change's PRD, `shaping/shared-calendars--extend-invitations/PRD.md`, which is its one home, and the row leaves the shaping document's table. The archived OQ-2 row would now link to a removed row, so the same PR rewrites its **Deferred to** cell. The cell keeps the original destination as text and links the answer's home:

```markdown
| <a name="oq-2"></a>OQ-2 | Can an organizer extend an invitation that has expired? | design | this change | maintainer decision | extend-invitations OQ-1; answered in [extend-invitations PRD, FR-04](../../../../../shaping/shared-calendars--extend-invitations/PRD.md) | 2026-11-18, [promotion PR review](https://github.com/example/shared-calendars/pull/12#pullrequestreview-101) |
```

When `extend-invitations` is promoted and later canonized, those PRs move its PRD and update this link with the others into it.

The next regeneration drops the question from the index.

The skill's test fixture, `tests/fixtures/open-questions/`, holds these documents at step 2, and `tests/open-questions.bats` walks them through each later step.
