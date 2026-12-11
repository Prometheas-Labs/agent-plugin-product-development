# Open Questions

Load this reference when you record, defer, answer or check an open question in any product document, or regenerate the open-questions index. Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

An open question is an unchecked assumption or an undecided choice. Record it in the one document it concerns, with what it blocks and how it will be answered. Every question carries a blocking level, so a question that stops ratification looks different from one that can wait until after launch.

This reference defines what the checks read. The ratification and handoff workflows run the design-level and implementation-level checks, and [the release check](#the-release-check) is below. [open-question-triage.md](open-question-triage.md) says how the maintainer works through the questions they find.

## What each question records

### Blocking level

What the question holds back, and when that is checked:

| Blocking level | Blocks | Checked |
|----------------|--------|---------|
| `design` | Ratification of the change | When the promotion PR is prepared, and again just before it merges |
| `implementation` | Sending the handoff | Before the handoff is sent |
| `release` | The ship decision, or a step in the delivery plan | Before the ship signal fires, or before the step is executed ([The release check](#the-release-check)) |
| `none yet` | Nothing yet | Must be classified before the change's next check |

A check passes when no open question that names its target sits at the checked level or an earlier one, and none is `none yet`. An approved deferral satisfies the check.

A `design` question that is still open at the handoff fails that check too. The change was ratified with its design questions settled or deferred, so this one was added later and needs a decision before work goes on.

### Resolution method

How the question gets answered:

- `research`: reading, interviews or analysis.
- `spike`: a disposable prototype ([idea-discovery-and-spikes.md](idea-discovery-and-spikes.md#spikes)).
- `maintainer decision`: the maintainer chooses.
- `measurement after shipping`: data gathered once the change is live.

A question answered by `measurement after shipping` can't block the ship decision it measures. Classify it as `none yet`, or as `release` for a later step in the delivery plan. As a `release` question it names only delivery-plan steps, by path and anchor outside any change's documents, and never a change.

### What it applies to

Each question names what it blocks, in its Blocks cell. Separate several targets with commas.

| Target | Meaning |
|--------|---------|
| `this change` | The change that the document belongs to, `{feature}/{change}`. Use it only in a change's own documents: its shaping document, PRD or TRD. The meaning survives the move from `shaping/` to `features/` at promotion. |
| `this document` | The document the question is in, such as the delivery plan or a vision companion |
| `{feature}/{change}` | That change |
| A document path, such as `roadmap.md` | The whole document |
| A path and anchor, such as `roadmap.md#invitation-extension` | That step, when the document is the delivery plan; otherwise the named heading or anchor |

- **A question that names one of a change's documents**, by `this document` or by path, also holds that change's checks.
- **A question that blocks a whole document** blocks every step in it. The check on `roadmap.md#broader-rollout` lists the delivery plan's own `this document` questions as well as the questions that name that step.
- **A product-wide `release` question** blocks only the targets it names. A question about regional sender rules that names `shared-calendars/invite-expiry` holds that change's ship decision and no other.

**A document target must resolve** to its file and to the heading or HTML anchor it names. A document target is a path ending in `.md`, or a path and anchor, written plainly or as a link. A step's anchor is its heading's anchor as GitHub generates it, so `## Broader rollout` is `#broader-rollout`.

When you rename a heading that a Blocks cell names, or move its document, update those Blocks cells in the same PR. Otherwise the block would silently clear, so every command refuses to run while a target does not resolve, and `blocking` refuses a target that names a missing document or step.

## Identity

Each question has an ID that is unique within its document, such as `OQ-3`. Its table row starts with an HTML anchor, `<a name="oq-3"></a>`, because a table row creates no link target on its own. Elsewhere, refer to the question with a link, `<document path>#oq-3`.

Give a new question the next number its document has never issued, so an old link never points at a different question. Answered questions leave the table, so the remaining rows don't show the highest number. Check the document's Git history with `git log --follow -p -- <document>`, which follows the document across committed moves. If it was moved and the move is not committed yet, check the history of its prior path too.

When a document moves, update the links to its questions, like any other link in the bundle. The index generator refuses to run while a question link it [checks](#history) does not resolve.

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

The commands read a table as an open-questions table when any of these holds: it sits under an `## Open Questions` heading, its first columns are `ID` and `Question`, or a row carries a question ID. Its header must then match the columns exactly, so a typo such as `Blocking Level` is refused instead of hiding the table's questions.

A table counts with or without its outer pipes, as GitHub renders it either way. It ends where GitHub ends it: at a blank line, or at a line that starts a blockquote, heading, list item or code fence.

The PRD and TRD structures in [requirements.md](requirements.md#open-questions-table) use this table.

## Deferral

A question can be deferred to a shaping item, a later change, or a step in the delivery plan. To defer it:

1. Get the maintainer's approval. An approved deferral satisfies the current check.
2. Give the target its own row, whose Question cell ends with a link back to the original: `Deferred from [<label>](<path to the original>#oq-N).` If the target document or step doesn't exist yet, create it now.
3. In the original row, set **Deferred to** to a link to the target's row: `[<label>](<path>#oq-N)`.
4. Set **Approval** to the date as `YYYY-MM-DD`, a comma, and where the maintainer approved it: a link to the comment or review, or an issue or PR number. For example, `2026-11-18, [promotion PR review](https://github.com/example/shared-calendars/pull/12#pullrequestreview-101)`.

A deferral counts only while its target row exists outside the change archive and links back. Otherwise every command refuses to run.

A target row may itself be deferred onward, but the chain must end in a row that is still open. The commands refuse a chain that loops, such as a row deferred to its own anchor or two rows deferred to each other.

## Homes

| Question about | Where it lives |
|----------------|----------------|
| One document | That document's open-questions table |
| A research note's evidence | The register, or the change it concerns. Notes are never edited, so never the note. |
| The product's direction | The register. The vision has no Open Questions section. |
| The whole product | The register. The question names its targets; `this change` has no meaning there. |
| Something a foundation snapshot's table once held, if it is still live | The register, or the document it now concerns. Snapshots are never edited either. |

The register is `docs/product/open-questions.md`, an OKF concept of type `open-questions` that `scripts/init.sh` scaffolds. It also carries a generated index of every open or deferred question in `docs/product/`, with its ID, blocking level, targets and link.

### When a question is answered

Do all of this in one PR:

1. Write the answer in its one home: the PRD, TRD or delta of the change that settles it. Use an ADR or a Decision entry in the feature log only when no change record holds the answer.
2. Remove the question's row. A deferred question is answered at the end of its chain, so this is the last target's row. The index drops the question at the next regeneration.
3. Remove every row deferred to that one, directly or through other rows, except rows in the change archive.
4. Keep an archived row as history, but rewrite its **Deferred to** cell, which would otherwise link to a removed row. Keep the original destination as plain text and link the answer's home: `extend-invitations OQ-1; answered in [<label>](<link to the answer's home>)`.

### When an answer's home moves

Any home can move later. Canonization archives a change's records, and a feature merge can delete a feature bundle with its log and change archive.

| What happens to the home | What to do with the links into it, archived rows included |
|--------------------------|-----------------------------------------------------------|
| It moves | Whoever moves the document updates them |
| A feature merge deletes it | Point them at the lineage-log entry that records the merge, which names where the content went and the last commit that had it |
| The change that settled the question is dropped, and its PRD deleted | Point them at the lineage-log entry that records the drop |

### History

Questions in these places are history. They never block anything, the index leaves them out, and the checks ignore their tables:

- the change archive, `features/{feature}/changes/archive/`;
- the foundation snapshots, which are the approved copies of the vision and the constitution under `docs/product/visions/` and `docs/product/constitutions/`. A snapshot keeps any table it was approved with.

Links to question anchors are a separate matter:

| A question link in | Must it resolve? |
|--------------------|------------------|
| A live document, links into the change archive included | Yes |
| A document in the change archive | Yes |
| An archived original that [modernization](modernization.md) keeps byte for byte | No. The commands don't follow its links, so history never blocks a live check. |
| A foundation snapshot | No. The commands don't follow its links, so a removed question or a renamed heading fails nothing. |

## The index generator

`scripts/open-questions.py` reads every product document in `docs/product/` except the reserved files (`index.md`, `log.md`, `README.md`, `AGENTS.md`) and the foundation snapshots. In the change archive it reads only the question links ([History](#history)). It identifies archived originals as the OKF profile does ([okf-profile.md](okf-profile.md#files-in-the-bundle)).

```bash
# Rewrite the index in docs/product/open-questions.md.
python3 "<skill-dir>/scripts/open-questions.py" index docs/product

# Exit 1 if the index is stale or a table or question link is invalid. Writes nothing; for CI.
python3 "<skill-dir>/scripts/open-questions.py" check docs/product

# List the open questions that hold a target at a check point. Exit 1 if any do.
python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product shared-calendars/invite-expiry --level design
```

Run the commands from the project root. `<skill-dir>` is the directory that holds this skill's `SKILL.md`, wherever the plugin is installed. The script stays there, since `scripts/init.sh` copies no scripts into the project. While feature folders written with 0.1.0 await modernization, every command takes `--pending` ([While modernization is in progress](#while-modernization-is-in-progress)).

Every command first validates the tables and refuses to continue on any of these:

- **Table:** other columns, an ID without its matching anchor, a duplicate ID in one document, or an unknown blocking level or resolution method.
- **Deferral:** a target that is not a link to an open question row that links back, a chain that loops, or an approval without a real date and a link or an issue or PR number for where it was given.
- **Blocks cell:** `this change` outside a change directory, or a document or step that does not resolve.
- **Measurement after shipping:** a question with this method that blocks ratification or the handoff, or that is `release`-level and names anything but a delivery-plan step.
- **Links:** a link to a question anchor that does not resolve, in any document whose links must ([History](#history)). Links may be inline, with or without a title (`[OQ-2](PRD.md#oq-2 "Expiry decision")`), or reference-style (`[label][ref]` with a `[ref]: path#oq-N` definition).

Regenerate the index in the same PR that adds, defers, answers or moves a question. The index sits between two marker comments in the register. The generator:

- replaces everything between the markers, so running it twice changes nothing;
- adds an `## Index` section at the end of a register without the markers;
- copies each question's text, with its relative links rewritten to resolve from the register;
- refuses to run if a link in the index would not resolve, to its file or to the heading or HTML anchor it names.

## The release check

Run it before the ship signal fires for a ratified change, and before a step in the delivery plan is executed:

```bash
# Before a change's ship signal fires.
python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product {feature}/{change} --level release

# Before a delivery-plan step is executed.
python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product roadmap.md#<step> --level release
```

- The check passes when the command exits 0. On exit 1, fix any error it reports, such as an invalid table, link or target. Work through any questions it lists with the maintainer ([open-question-triage.md](open-question-triage.md)). Then run it again.
- When a delivery-plan step fires a change's ship signal, both checks must pass.
- Whoever fires the ship signal runs the check, on the current tree. When merging the implementation PR is the ship signal, the implementation workflow runs it before that merge.
- While feature folders written with 0.1.0 await modernization, exit 0 is [not enough](#while-modernization-is-in-progress).

## While modernization is in progress

Until the last feature folder written with 0.1.0 is converted ([modernization.md](modernization.md)), the folders still in that layout hold 0.1.0 question tables, which fail every command. Until then, run every command, the gates' `blocking` checks included, with one `--pending` for each folder still in the 0.1.0 layout:

```bash
python3 "<skill-dir>/scripts/open-questions.py" blocking --pending {unconverted} docs/product {feature}/{change} --level design
```

**A gate passes only when both hold**, at ratification, the handoff and the release check:

1. The check exits 0.
2. The maintainer reads the question tables still in the 0.1.0 format, in each pending folder's `PRD.md` and `TRD.md`, and finds no question that holds the target. The maintainer triages any that might ([open-question-triage.md](open-question-triage.md)).

The second step is needed because the commands skip those rows. They are missing from `blocking`'s output, from the generated index and from the triage workflow's listing.

What the commands do with `--pending`:

| Content | Handling |
|---------|----------|
| Everything outside the pending folders, converted folders included | Validated in full: tables, question links and the index |
| A table in a pending folder | Not validated |
| A row in a table still in the 0.1.0 format | Skipped |
| A valid row in a pending folder | Counts: it is indexed, and `blocking` sees it |
| A question link, or a Blocks target that names a document, between a pending folder and anything outside the pending folders, in either direction | Checked |
| A question link or Blocks target between pending folders, or within one | Not validated where it stands. A link that a valid row puts in the generated index must still resolve, or `index` and `check` refuse to run. |

The commands refuse, with exit status 2, a `--pending` that names a folder not in the 0.1.0 layout. That is a folder with a feature overview, `{feature}-spec.md`, or a `changes/` directory, one with no `PRD.md`, or one whose `PRD.md` or `TRD.md` has front matter. `scripts/okf-profile.py` takes the same `--pending` ([okf-profile.md](okf-profile.md#checks)).

After the last conversion, run the commands without `--pending`.

## Worked example

One question on the change `invite-expiry` to the `shared-calendars` feature, from creation through deferral to its answer.

**1. Created.** While the PRD is drafted, the maintainer asks whether an organizer can extend an invitation once it expires. Nobody knows yet, and the answer changes the requirements, so it blocks ratification. The PRD in `shaping/shared-calendars--invite-expiry/` gets a row, and the index lists it:

```markdown
| <a name="oq-2"></a>OQ-2 | Can an organizer extend an invitation that has expired? | design | this change | maintainer decision | — | — |
```

**2. Deferred.** When the promotion PR is prepared, the design-level check lists OQ-2. The maintainer rules that extension is a change of its own and approves the deferral in a review comment on 2026-11-18. The PR creates the shaping document `shaping/shared-calendars--extend-invitations/extend-invitations.md` with the target row:

```markdown
| <a name="oq-1"></a>OQ-1 | Can an organizer extend an invitation that has expired? Deferred from [invite-expiry OQ-2](../shared-calendars--invite-expiry/PRD.md#oq-2). | design | this change | maintainer decision | — | — |
```

and records the deferral on the original:

```markdown
| <a name="oq-2"></a>OQ-2 | Can an organizer extend an invitation that has expired? | design | this change | maintainer decision | [extend-invitations OQ-1](../shared-calendars--extend-invitations/extend-invitations.md#oq-1) | 2026-11-18, [promotion PR review](https://github.com/example/shared-calendars/pull/12#pullrequestreview-101) |
```

The check passes. The promotion PR moves the PRD to `features/shared-calendars/changes/invite-expiry/PRD.md`, so it updates both links:

- the back-link in the shaping document becomes `../../features/shared-calendars/changes/invite-expiry/PRD.md#oq-2`;
- the PRD's link becomes `../../../../shaping/shared-calendars--extend-invitations/extend-invitations.md#oq-1`.

If the PR had missed one, the index generator would have refused to run and named the broken link. The index now lists both rows, the original as deferred and the target as open.

**3. Canonized.** `invite-expiry` ships, and the canonization PR archives it to `features/shared-calendars/changes/archive/2026-12-02-invite-expiry/`. The PRD moves again, so the PR updates both links again:

- the back-link becomes `../../features/shared-calendars/changes/archive/2026-12-02-invite-expiry/PRD.md#oq-2`;
- the archived PRD's link gains a level, `../../../../../shaping/shared-calendars--extend-invitations/extend-invitations.md#oq-1`.

The archived PRD keeps OQ-2 as history. The index drops it and keeps the target row, which is still open.

**4. Answered.** Months later the maintainer decides that an organizer can extend an expired invitation once, by 7 days. The answer becomes requirement FR-04 in `shaping/shared-calendars--extend-invitations/PRD.md`, its one home, and the row leaves the shaping document's table. The same PR rewrites the archived row's **Deferred to** cell, which would otherwise link to a removed row:

```markdown
| <a name="oq-2"></a>OQ-2 | Can an organizer extend an invitation that has expired? | design | this change | maintainer decision | extend-invitations OQ-1; answered in [extend-invitations PRD, FR-04](../../../../../shaping/shared-calendars--extend-invitations/PRD.md) | 2026-11-18, [promotion PR review](https://github.com/example/shared-calendars/pull/12#pullrequestreview-101) |
```

The next regeneration drops the question from the index. When `extend-invitations` is promoted and later canonized, those PRs move its PRD and update this link too.

The skill's test fixture, `tests/fixtures/open-questions/`, holds these documents at step 2, and `tests/open-questions.bats` walks them through each later step.
