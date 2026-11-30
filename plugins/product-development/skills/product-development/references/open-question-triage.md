# Open-Question Triage

Load this reference when the maintainer works through open questions: when a check lists questions that hold a change, before a promotion PR is prepared or a handoff is sent, or when the maintainer asks to triage. Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

[open-questions.md](open-questions.md) owns the register and the levels: the table, blocking levels, resolution methods, IDs, deferral records and homes. This reference owns the triage workflow that applies them.

## The loop

The loop takes one question at a time. Never batch decisions: each question gets its own explanation, recommendation and ruling before the next one starts. The maintainer can stop at any point; questions not yet reached stay as they are.

### 1. Enumerate

List the questions to triage. While feature folders written with 0.1.0 await modernization, every command here runs with one `--pending` for each of them, as the check that started the loop did ([While modernization is in progress](open-questions.md#while-modernization-is-in-progress)):

- For a check point, the questions that hold the change there: `python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product {feature}/{change} --level <level>`.
- For a wider pass, the generated index in `docs/product/open-questions.md`.

Run the script from the project root. `<skill-dir>` is the directory that holds this skill's `SKILL.md`, wherever the plugin is installed.

Order them `none yet` first, since each must be classified before the change's next check, then `design`, `implementation` and `release`.

### 2. Explain

In two or three sentences: what the question asks, which document holds it, and what depends on the answer.

### 3. Classify

Recommend a blocking level, with the reason:

| Blocking level | Choose it when the question |
|----------------|-----------------------------|
| `design` | blocks ratification: its answer changes the requirements, deltas or scope the maintainer ratifies |
| `implementation` | blocks the handoff: the design holds either way, but implementation cannot start without the answer |
| `release` | blocks the ship decision, or a step in the delivery plan: the change can be built, but not shipped, without it |
| `none yet` | blocks nothing yet; classify it before the change's next check |

Recommend a resolution method as well: `research`, `spike`, `maintainer decision` or `measurement after shipping`. A question answered by measurement after shipping can't block the ship decision it measures ([open-questions.md](open-questions.md#resolution-method)).

### 4. Recommend an action

Recommend one, concisely, with the reason:

- **Answer it now.** The maintainer decides, or the research or spike has already been done.
- **Keep it open** at the recommended level and method.
- **Defer it** to a shaping item, a later change or a step in the delivery plan.

### 5. The maintainer rules

Apply only what the maintainer approves.

- **Answered:** write the answer in its one home, the PRD, TRD or delta of the change that settles it. An ADR or a Decision entry in the feature log is the home only when no change record holds it. Then remove the row and apply the register's cleanup in the same PR ([open-questions.md](open-questions.md#homes)): a deferred question is answered at its target, at the end of its chain, and every row deferred to it, directly or through other rows, goes too, so no row is left deferred to a removed row. A linked row in the change archive stays as history; rewrite its **Deferred to** cell to keep the original destination as plain text and link the answer's home. A choice of technology follows [tech-decisions.md](tech-decisions.md); a claim about a law, regulation or standard follows [compliance-research.md](compliance-research.md). An answer that changes the meaning of a ratified document is a revision of the change, drafted in `shaping/` ([changes-and-deltas.md](changes-and-deltas.md#changing-a-ratified-change)).
- **Kept open:** set its **Blocking level** and **Resolution** cells.
- **Deferred:** a deferral is recorded, needs maintainer approval, and names where the question went. Fill **Deferred to** with a link to the target's row and **Approval** with the date and where the maintainer approved it. Create the target row with its back-link, creating the target document if it doesn't exist yet ([open-questions.md](open-questions.md#deferral)). An approved deferral satisfies the current check.

### 6. Tell downstream owners

When the ruling affects work that someone else owns later, such as another feature's change or an issue in another repository, draft a comment for that owner ([downstream-comments.md](downstream-comments.md)). A target inside `docs/product/` gets a deferral row instead.

### 7. Regenerate and continue

Regenerate the index in the same PR, `python3 "<skill-dir>/scripts/open-questions.py" index docs/product`, with the same `--pending` as the check, then take the next question. When the list is done, run the check that started the loop again.
