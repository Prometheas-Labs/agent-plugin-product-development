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

**Answered.** Write the answer in its one home and clean up the rows, all in one PR, with the steps in [When a question is answered](open-questions.md#when-a-question-is-answered). They cover the rows deferred to this one and any linked row in the change archive. Some answers follow another reference as well:

| The answer | Follow |
|------------|--------|
| Chooses a technology | [tech-decisions.md](tech-decisions.md) |
| Makes a claim about a law, regulation or standard | [compliance-research.md](compliance-research.md) |
| Changes the meaning of a ratified document | [Changing a ratified change](changes-and-deltas.md#changing-a-ratified-change): it is a revision of the change, drafted in `shaping/`, not an edit to the ratified document |

**Kept open.** Set its **Blocking level** and **Resolution** cells.

**Deferred.** A deferral needs the maintainer's approval. Record it with the steps in [Deferral](open-questions.md#deferral): the target's row with its back-link, and the original row's **Deferred to** and **Approval** cells. An approved deferral satisfies the current check.

### 6. Tell downstream owners

When the ruling affects work that someone else owns later, such as another feature's change or an issue in another repository, draft a comment for that owner ([downstream-comments.md](downstream-comments.md)). A target inside `docs/product/` gets a deferral row instead.

### 7. Regenerate and continue

Regenerate the index in the same PR, `python3 "<skill-dir>/scripts/open-questions.py" index docs/product`, with the same `--pending` as the check, then take the next question. When the list is done, run the check that started the loop again.
