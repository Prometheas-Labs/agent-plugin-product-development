# Downstream Comments

Load this reference when a decision in a change affects work that someone else owns later: an issue in this or another repository, another team's integration, or a consumer the change's provenance names. Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

The skill drafts comments for downstream owners. Posting waits for the maintainer's approval.

## Find who is affected

Look in:

- the **Affected consumers** row of the change's provenance record ([changes-and-deltas.md](changes-and-deltas.md#provenance));
- the ruling on an open question during triage ([open-question-triage.md](open-question-triage.md)), especially a deferral to work owned outside `docs/product/`;
- dependency tables and links to issues in the PRD and TRD;
- the overlap report, when the ordering the maintainer chose delays another owner's change.

A downstream target inside `docs/product/`, such as a shaping document or a step in the delivery plan, gets an open-question row with a deferral instead of a comment ([open-questions.md](open-questions.md#deferral)). Comments are for owners outside the bundle.

## Draft each comment

One comment per target. Each comment:

- says what was decided, in one or two sentences;
- links its source: the document and anchor at a commit, or the PR or review where the maintainer decided, so the reader can check it;
- cites the primary source for any claim about a law, standard or external technology ([compliance-research.md](compliance-research.md));
- says what the owner must revisit, in an explicit sentence: "Revisit [<document or decision>](<link>) when resolving this issue.";
- separates what this change settles from what it leaves to the owner.

```markdown
The `shared-calendars/invite-expiry` change expires an invitation that has no response 14 days after it was sent, and an expired invitation cannot be accepted ([PRD, FR-12](https://github.com/example/shared-calendars/blob/4f2a9c1/docs/product/features/shared-calendars/changes/invite-expiry/PRD.md)).

Revisit [invite-expiry FR-12](https://github.com/example/shared-calendars/blob/4f2a9c1/docs/product/features/shared-calendars/changes/invite-expiry/PRD.md) when resolving this issue: calendar sync must not import an expired invitation as pending. How sync shows the expiry date is yours to decide.
```

## Approval

Show the maintainer every draft, with its target. Post only the comments the maintainer approves, as approved. One approval covers the comments it names, no others. Posting can go to whatever GitHub helper workflow the project uses, after the approval.

Once the maintainer approves a comment and it is posted, link it from the change's provenance record if it records a decision the bundle needs. When the comment is where the maintainer approved a deferral, it can also go in that row's dated **Approval** cell, as `YYYY-MM-DD, [comment](<url>)`. An active deferral's **Deferred to** links the target's row in the bundle, never a comment: a deferral to work outside `docs/product/` still names a target row inside it, such as a step in the delivery plan, and the validator refuses anything else ([open-questions.md](open-questions.md#deferral)). Once the target is answered, its row goes. A row kept as history in the change archive keeps the original destination as plain text and links the answer's home ([open-questions.md](open-questions.md#homes)).
