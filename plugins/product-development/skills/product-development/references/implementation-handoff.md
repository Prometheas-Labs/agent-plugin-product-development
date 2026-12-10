# Implementation Handoff

Load this reference when a change's promotion PR merges, or when you check whether its handoff can be sent. It defines what the handoff gives the implementation workflow, when it is drafted and when it is sent. Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

The handoff is drafted at ratification and sent once no implementation-level question remains open. It is the boundary between this skill and implementation: nothing before it implies that implementation may start.

## Contents

The handoff gives the implementation workflow:

- **the ratified change:** its PRD, TRD and deltas, in `docs/product/features/{feature}/changes/{change}/`. That is every delta in the change, including the feature-qualified ones under `deltas/{target-feature}/` for each other feature it touches ([changes-and-deltas.md](changes-and-deltas.md#deltas));
- **its stories and scenarios:** one link per whole-file entry in the change's deltas, feature-qualified ones included, and the app-local scenario files the promotion PR listed. An added or revised file's payload is in the change: under `stories/` and `scenarios/` for the change's own feature, and under `{target-feature}/stories/` and `{target-feature}/scenarios/` for another feature. A file the change removes has no payload in the change; link it at the root of the feature it leaves, `features/{feature}/` or `features/{target-feature}/`, and mark it removed. Check that each path exists at the promotion PR's merge commit, `git cat-file -e <merge-sha>:<path>`, before you list it;
- **the affected feature spec:** every document a delta targets, and the overview of each feature a delta touches. A `DOCUMENT` entry that writes a new facet spec targets a document that does not exist yet, so the handoff names the delta instead. A `DOCUMENT` entry that rewrites an existing document, such as the feature overview, links the document as it stands at the merge commit and names the delta that rewrites it. For a feature's first change, which has no shipped spec yet, the change's deltas describe the spec to be: their `DOCUMENT` entries and added units;
- **answers since ratification:** each answer the maintainer approved after the merge, with the question it answers;
- **the foundation documents:** the approved constitution and vision, with their versions;
- **the project's ship signal, and any open release-level questions,** with the release checks that must pass before the signal fires: the change's, and the step's when a delivery-plan step fires it.

It also carries the provenance record's non-goals and boundaries from the PRD, so the implementation workflow knows what to leave alone.

It carries the tagging instruction too: new code for the change links to the change's feature, by an `@feature` tag or, for a file that can't hold a comment, such as an asset, by the path convention; code for a feature-qualified delta links to the target feature ([feature-tags.md](feature-tags.md#tagging-new-code)). The feature-tag check validates only that referenced feature IDs exist; reviewers verify the intended mapping against the handoff.

The handoff links the documents rather than copying them. The ratified documents stay pinned to the promotion PR's merge commit: that is what the maintainer ratified, and a later change may already be editing the working copy. Resolve an app-local scenario file the same way, `git show <merge-sha>:<path>`.

An answer approved after the merge is linked separately, with the question it answers. Link the question at a commit where its row exists: the merge commit if the row was there at ratification, otherwise the commit that added it. Link the answer at the commit that recorded it. Such an answer leaves the ratified design as it was: an implementation-level question is one the design holds either way. Its answer is recorded in a PR of its own, which the maintainer approves ([open-question-triage.md](open-question-triage.md)), in the one home the register's home rule ([open-questions.md](open-questions.md#homes)) gives it: the PRD, TRD or delta of the change that settles it, or an ADR or a Decision entry in the feature log when no change record holds it. A change of meaning is a revision of the ratified change: it is drafted in `shaping/` and ratified again ([changes-and-deltas.md](changes-and-deltas.md#changing-a-ratified-change)), and the handoff waits for it.

The open release-level questions are listed and linked as of the commit the handoff is sent from, not the merge commit, because questions are added and answered after ratification. The list tells the implementation workflow what still holds the ship decision. Whoever fires the ship signal runs the release check on the current tree, not on the list.

## When it is drafted

Draft the handoff when the promotion PR merges, from the merge commit. The draft is not a product document: it has no OKF type and it repeats what the ratified documents hold, so it is not committed under `docs/product/`. Show it to the maintainer.

## When it is sent

Send the handoff once no implementation-level question remains open. Run the implementation-level check just before sending, since questions can be added after the draft was written:

```bash
python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product {feature}/{change} --level implementation
```

Run it from the project root. `<skill-dir>` is the directory that holds this skill's `SKILL.md`, wherever the plugin is installed. The handoff's own commands use the same form, so whoever fires the ship signal runs the script from the installed skill.

It can be sent when the check exits 0. While feature folders written with 0.1.0 await modernization, the check runs with `--pending`, and sending also needs the maintainer to read the pending folders' 0.1.0 question tables and find none that holds the change. The check fails on any open `design`, `implementation` or `none yet` question that names the change without an approved deferral ([open-questions.md](open-questions.md#blocking-level)). On exit 1, work through the listed questions with the maintainer ([open-question-triage.md](open-question-triage.md)), then run the check again. While feature folders written with 0.1.0 await modernization, the check runs with `--pending` and the maintainer triages their questions too ([While modernization is in progress](open-questions.md#while-modernization-is-in-progress)).

Before sending, add the answers approved since the draft. Then list the open release-level questions in the handoff, from the check run on the commit the handoff is sent from, and record that commit; when a delivery-plan step fires the ship signal, list the step's check too ([The ship signal and the release check](#the-ship-signal-and-the-release-check)). They don't hold the handoff; they hold the ship decision:

```bash
python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product {feature}/{change} --level release
```

Sending means giving the handoff to the implementation workflow, for example by filing it as the implementation issue. Filing the implementation issue, posting downstream comments and moving board cards each need the maintainer's approval, whichever workflow does them (`SKILL.md`, GitHub Writes).

## The ship signal and the release check

The handoff names the project's ship signal: the event that makes the change live, such as the implementation PR merging, a release, or a feature flag reaching everyone. Whoever fires the ship signal runs the release check first: `python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product {feature}/{change} --level release` must exit 0 (`SKILL.md`, Release Check). If merging the implementation PR is itself the ship signal, the implementation workflow runs it before that merge. When a delivery-plan step fires the ship signal, the handoff carries both checks, the change's and the step's, `python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product roadmap.md#<step> --level release`, with the step taken from the ship signal it names; both must exit 0. While feature folders written with 0.1.0 await modernization, each check runs with `--pending` and passes only when it exits 0 and the maintainer, reading the pending folders' 0.1.0 question tables by hand, finds none that holds the change or the step; the maintainer triages any that might ([While modernization is in progress](open-questions.md#while-modernization-is-in-progress)). The handoff carries that note, since the implementation workflow may fire the signal.

When the signal fires, a Shipped entry in the feature log records it with its evidence, and canonization follows ([canonization.md](canonization.md)).

## Where the skill stops

The skill drafts the handoff and stops there. It does not prescribe how implementation runs, and execution plans stay out of Git. The `delivery-engineering` plugin, or whatever workflow the project uses, takes it from there, scoped to the implementation PR. That workflow may hand back a reviewed PR for a human to merge. That is a different handoff, and it is the implementation workflow's own.

Promotion review checks design authority, delta validity and overlap ([promotion-review.md](promotion-review.md)). Implementation review checks the code against the handoff.

## Template

List one line per file. `{target-feature}` stands for each other feature a feature-qualified delta touches; leave those lines out when there is none.

````markdown
# Handoff: {feature}/{change}

<One sentence: what the change does and why.>

Ratified by promotion PR #<n>, merge commit `<merge-sha>`. Read the ratified documents below at that commit; later answers are linked at their own commits.

## The ratified change

- PRD: `docs/product/features/{feature}/changes/{change}/PRD.md`
- TRD: `docs/product/features/{feature}/changes/{change}/TRD.md`
- Deltas: `docs/product/features/{feature}/changes/{change}/deltas/<facet>.delta.md`, one per document in the change's own feature
- Deltas against other features: `docs/product/features/{feature}/changes/{change}/deltas/{target-feature}/<facet>.delta.md`, one per document

## Stories and scenarios

- `docs/product/features/{feature}/changes/{change}/stories/<story>.md`
- `docs/product/features/{feature}/changes/{change}/scenarios/<scenarios>.feature`
- `docs/product/features/{feature}/changes/{change}/{target-feature}/stories/<story>.md`
- `docs/product/features/{feature}/changes/{change}/{target-feature}/scenarios/<scenarios>.feature`
- Removed: `docs/product/features/{feature}/<stories or scenarios>/<file>` or `docs/product/features/{target-feature}/<stories or scenarios>/<file>`, one per `REMOVED` whole-file entry, or "none"
- App-local: `apps/{surface}/docs/features/{feature}/scenarios/<scenarios>.feature`, or "none"

## Affected feature spec

- `docs/product/features/{feature}/{feature}-spec.md`
- `docs/product/features/{feature}/<facet>.md`, for each `deltas/<facet>.delta.md`
- `docs/product/features/{target-feature}/{target-feature}-spec.md`
- `docs/product/features/{target-feature}/<facet>.md`, for each `deltas/{target-feature}/<facet>.delta.md`
- For a new facet spec a `DOCUMENT` entry writes: "not yet written; see `<delta path>`"
- For an existing document a `DOCUMENT` entry rewrites: its path, then "rewritten by `<delta path>`"

## Answers since ratification

- <question link at a commit where its row exists>: answered in <its home and anchor> at `<sha>`, PR #<m>; or "none"

## Foundation documents

- Constitution v<x.y.z>: `docs/product/constitution.md`
- Vision v<x.y.z>: `docs/product/vision.md`

## Boundaries

<The PRD's non-goals and boundaries, as listed in its provenance record.>

## Feature tags

New code for this change carries `@feature {feature}`, or sits under `features/{feature}/` when the file can't hold a comment; code for a delta against another feature names `{target-feature}` the same way. The feature-tag check validates only that referenced feature IDs exist; reviewers verify this mapping. See the skill's `references/feature-tags.md`.

## Ship signal

<The project's ship signal.> Before firing it, run `python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product {feature}/{change} --level release`; it must exit 0. If merging the implementation PR is the ship signal, run it before that merge.

<If a delivery-plan step fires the ship signal: roadmap.md#<step>, the step the signal executes.> This signal executes the delivery-plan step `roadmap.md#<step>`, so run both checks: the change's, above, and the step's, `python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product roadmap.md#<step> --level release`. Both must exit 0.

<If any feature folder written with 0.1.0 still awaits modernization:> Run each check with one `--pending` for each feature folder written with 0.1.0 still awaiting modernization: <the folders>. The checks skip their 0.1.0 rows, so the maintainer reads the 0.1.0 question tables in those folders by hand: before sending, to list any open release question that applies below, and again before firing, to triage any question that might hold the change or the step. See the skill's `references/open-questions.md#while-modernization-is-in-progress`.

Open release-level questions, as of `<sha>`, the commit this handoff was sent from<, from both checks when a step fires the signal><, and from the 0.1.0 question tables the maintainer reviewed by hand in the folders still awaiting modernization>:

- <link and question, or "none">

When the signal fires, record it, with its evidence, in a Shipped entry in `docs/product/features/{feature}/log.md`.
````

## Example: a feature's first change

The `shared-calendars` feature has no shipped spec yet. Its first change, `event-invitations`, was ratified by promotion PR #87, merge commit `4f2a9c1`, so its feature overview is metadata-only and the change's deltas describe the spec to be. The draft, written when the PR merged, waits on one implementation-level question: TRD OQ-1, whether the in-app inbox polls for invitations or the server pushes them. Either way the ratified design holds. A spike answers it: the server pushes them. With the maintainer's approval, PR #91 writes the answer into the TRD's Inbox delivery section and removes the row; it merges as `9b1e07d`. The ratified documents stay pinned to `4f2a9c1`, and the answer is linked at `9b1e07d`. The implementation-level check then exits 0 on `9b1e07d`, and with the maintainer's approval the handoff is filed as the implementation issue:

````markdown
# Handoff: shared-calendars/event-invitations

An organizer invites people to an event and sees each response: the first version of shared calendars.

Ratified by promotion PR #87, merge commit `4f2a9c1`. Read the ratified documents below at that commit; later answers are linked at their own commits.

## The ratified change

- PRD: `docs/product/features/shared-calendars/changes/event-invitations/PRD.md`
- TRD: `docs/product/features/shared-calendars/changes/event-invitations/TRD.md`
- Deltas: `docs/product/features/shared-calendars/changes/event-invitations/deltas/shared-calendars-spec.delta.md` and `docs/product/features/shared-calendars/changes/event-invitations/deltas/invitations.delta.md`
- Deltas against other features: none

## Stories and scenarios

- `docs/product/features/shared-calendars/changes/event-invitations/stories/US-001-respond-to-invitation.md`
- `docs/product/features/shared-calendars/changes/event-invitations/scenarios/invitation-responses.feature`
- Removed: none
- App-local: none

## Affected feature spec

This is the feature's first change, so there is no shipped spec yet.

- `docs/product/features/shared-calendars/shared-calendars-spec.md`: metadata-only; rewritten by `docs/product/features/shared-calendars/changes/event-invitations/deltas/shared-calendars-spec.delta.md`, whose `DOCUMENT` entry completes it.
- `invitations.md`: not yet written; see `docs/product/features/shared-calendars/changes/event-invitations/deltas/invitations.delta.md`. Its `DOCUMENT` entry and added units, FR-01 and FR-02, write the invitations facet spec.

## Answers since ratification

- TRD OQ-1, `docs/product/features/shared-calendars/changes/event-invitations/TRD.md#oq-1` at `4f2a9c1`, poll or push: answered in the TRD's Inbox delivery section at `9b1e07d`, PR #91. The server pushes new invitations.

## Foundation documents

- Constitution v1.0.0: `docs/product/constitution.md`
- Vision v1.0.0: `docs/product/vision.md`

## Boundaries

Reminders are not part of this change.

## Feature tags

New code for this change carries `@feature shared-calendars`, or sits under `features/shared-calendars/` when the file can't hold a comment. The feature-tag check validates only that referenced feature IDs exist; reviewers verify this mapping.

## Ship signal

Release 3.0 reaching all users. Before widening the release to everyone, run `python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product shared-calendars/event-invitations --level release`; it must exit 0.

Open release-level questions, as of `9b1e07d`, the commit this handoff was sent from:

- `docs/product/features/shared-calendars/changes/event-invitations/PRD.md#oq-1`: Does release 3.0 wait until invitation emails are translated into every supported language?
- `docs/product/open-questions.md#oq-1`: Must invitation emails meet each region's rules for sender addresses before they go out?

When the signal fires, record it, with its evidence, in a Shipped entry in `docs/product/features/shared-calendars/log.md`.
````

The skill's test fixture, `tests/fixtures/handoff/`, holds the bundle as the promotion PR left it, and `tests/lifecycle-review-handoff.bats` runs the send condition on it.
