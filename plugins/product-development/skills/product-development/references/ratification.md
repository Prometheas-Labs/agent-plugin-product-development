# Ratification

Load this reference when you prepare a change's promotion PR, check it before the maintainer merges it, or act on its merge. It covers the ratification checks and what follows the merge. Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

Ratification is the maintainer's approval of a change, recorded by merging its promotion PR. No status edits and no changelog entries: a change's state comes from its path, and its history goes in the feature log (`log.md`).

Code alone never admits a spec, so a change whose code has already shipped still goes through promotion.

## 1. Prepare the promotion PR

**Shaping on the default branch.** The approved change must already be on the default branch in `shaping/{feature}--{change}/`, with every document the promotion PR moves: its shaping document, PRD, TRD, deltas, stories and platform-level scenarios.

If any document is missing there or differs from its approved version:

1. Land it first, in a PR of its own. The maintainer approves opening that PR, and merges it.
2. Branch the promotion PR from the result.

The promotion PR then shows the move from `shaping/` to `features/`, which board mapping reads to find promotions. A promotion PR closed without merging leaves the change in `shaping/`, back at Shaping ([board-mapping.md](board-mapping.md#closed-promotion-prs)).

Run these before the promotion PR is opened, and put each result in its body. Run the scripts from the project root; `<skill-dir>` is the directory that holds this skill's `SKILL.md`, wherever the plugin is installed ([okf-profile.md](okf-profile.md#indexes)).

1. **Collision check.** Check before moving anything. If the change is named `archive` (reserved for the change archive), `features/{feature}/changes/{change}/` already exists, the change name is used in the change archive, or a new feature's bundle already exists, stop and ask the maintainer. Never overwrite a ratified document during promotion.
2. **Overlap check.** Compare the change's deltas with every other change in flight that touches the same features ([changes-and-deltas.md](changes-and-deltas.md#overlap-check)). Put its report table in the PR body, or one line saying no overlap was found.
3. **Design-level check.** No open `design` or `none yet` question may name the change unless its deferral is approved ([open-questions.md](open-questions.md)):

   ```bash
   python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product {feature}/{change} --level design
   ```

   The check passes when the command exits 0. On exit 1, do this before the PR is opened: fix any error it reports, such as an invalid table, link or target. Work through any questions it lists with the maintainer ([open-question-triage.md](open-question-triage.md)). Then run it again.

   While feature folders written with 0.1.0 await modernization, exit 0 is not enough. Run the check with `--pending`. It passes only when the command exits 0 and the maintainer has read the question tables in each of those folders' `PRD.md` and `TRD.md` and found no question that still holds the change. The maintainer triages any that might ([While modernization is in progress](open-questions.md#while-modernization-is-in-progress)).
4. **Everything else still open.** Preparation also reports anything else that is still open, so the maintainer ratifies knowing what remains. List the change's open implementation-level and release-level questions in the PR body:

   ```bash
   python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product {feature}/{change} --level release
   ```

   Run it with the same `--pending` as the design-level check. Here the exit code doesn't gate anything; the design-level check already passed. The list says what will hold the handoff (implementation) and the ship decision (release).
5. **Indexes.** The PR moves documents, some of which hold questions, so regenerate both indexes in it from the project root before the review, and commit the result:

   ```bash
   python3 "<skill-dir>/scripts/open-questions.py" index --pending {unconverted} docs/product
   python3 "<skill-dir>/scripts/okf-profile.py" index --pending {unconverted} docs/product
   ```

   `--pending {unconverted}` stands for one `--pending` for each feature folder written with 0.1.0 that awaits modernization, so neither command fails on such a folder's question tables or writes an index into it ([While modernization is in progress](open-questions.md#while-modernization-is-in-progress)). With no such folder, drop it.

6. **Promotion review.** Review the PR against the checklist in [promotion-review.md](promotion-review.md), with the `spec-reviewer` agent where the harness has one, and include its findings. If the review leads to changes, regenerate the indexes again with step 5's commands, the same `--pending` included.

### The move

The promotion PR does everything listed under [Change directory](changes-and-deltas.md#change-directory). It moves the change's approved documents from `docs/product/shaping/{feature}--{change}/` into `docs/product/features/{feature}/changes/{change}/`, sets their OKF `status` to `stable`, adds a Ratified entry to the feature log and deletes the shaping directory. For a new feature, it also creates the feature bundle.

It also lists each app-local scenario file under `apps/{surface}/docs/features/{feature}/scenarios/` that the change adds or changes, so the maintainer ratifies surface-specific scenarios with the rest of the change.

Before you open the PR, show the maintainer the PR body and wait for their approval, as for every [write to GitHub](../SKILL.md#github-writes). The maintainer reviews the PR and orders or combines any overlapping changes.

A promotion PR body carries:

```markdown
## Change

`{feature}/{change}`: <one sentence on what it does and why>. Ratified entry added to `features/{feature}/log.md`.

## Overlap check

<report table, or "No other change in flight touches these spec units.">

## Open questions

- Design-level check: passed on <commit>.
- Still open, not blocking ratification: <ID, level and link for each, or "none">

## Promotion review

<findings, most severe first, or "No findings.">

## App-local scenario files

<each file under `apps/{surface}/docs/features/{feature}/scenarios/` the change adds or changes, or "none">
```

## 2. Check again before the merge

Just before the maintainer merges, run the overlap check and the design-level check again, against the PR's final head and the current `features/` tree:

1. Update the PR branch from the PR's base branch, the branch it merges into, so changes ratified there while this PR was open are counted.
2. Run both checks on the resulting final head.
3. If the branch moves again before the merge, update and run both again.
4. Record the commit and both results in the PR.

A new overlap or a newly open design-level question goes back to the maintainer, who orders or combines the changes, or settles or defers the question, before the merge.

## 3. Merge

Merging the promotion PR ratifies the change. The maintainer merges; the merge is the approval record. An agent never merges a promotion PR.

A promotion PR closed without merging leaves the change in `shaping/` or drops it; the lineage log records which ([feature-bundles.md](feature-bundles.md#lineage-log)).

## 4. After the merge

Once the promotion PR merges, the skill drafts the handoff for the ratified change ([implementation-handoff.md](implementation-handoff.md)). Implementation starts only once the handoff has been sent.
