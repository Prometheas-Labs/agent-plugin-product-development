# Implementation Handoff

Load this reference when a change's promotion PR merges, or when you check whether its handoff can be sent. It defines what the handoff gives the implementation workflow, when it is drafted and when it is sent. Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

The handoff is drafted at ratification and sent once no implementation-level question remains open. It is the boundary between this skill and implementation: nothing before it implies that implementation may start.

## Contents

The handoff gives the implementation workflow:

- **the ratified change:** its PRD, TRD and deltas, in `docs/product/features/{feature}/changes/{change}/`;
- **its stories and scenarios:** the change's `stories/` and `scenarios/`, and the app-local scenario files the promotion PR listed;
- **the affected feature spec:** the feature overview and each facet spec the deltas touch. For a feature's first change, which has no shipped spec yet, the change's deltas describe the spec to be: their `DOCUMENT` entries and added units;
- **the foundation documents:** the approved constitution and vision, with their versions;
- **the project's ship signal, and any open release-level questions,** with the release check that must pass before the signal fires.

It also carries the provenance record's non-goals and boundaries from the PRD, so the implementation workflow knows what to leave alone.

The handoff links the documents rather than copying them, each at the promotion PR's merge commit, because a later change may already be editing the working copy. Resolve an app-local scenario file the same way, `git show <merge-sha>:<path>`.

## When it is drafted

Draft the handoff when the promotion PR merges, from the merge commit. The draft is not a product document: it has no OKF type and it repeats what the ratified documents hold, so it is not committed under `docs/product/`. Show it to the maintainer.

## When it is sent

Send the handoff once no implementation-level question remains open. Run the implementation-level check just before sending, since questions can be added after the draft was written:

```bash
scripts/open-questions.py blocking docs/product {feature}/{change} --level implementation
```

Exit 0 means it can be sent. The check fails on any open `design`, `implementation` or `none yet` question that names the change without an approved deferral ([open-questions.md](open-questions.md#blocking-level)). On exit 1, work through the listed questions with the maintainer ([open-question-triage.md](open-question-triage.md)), then run the check again.

Then list the open release-level questions in the handoff. They don't hold the handoff; they hold the ship decision:

```bash
scripts/open-questions.py blocking docs/product {feature}/{change} --level release
```

Sending means giving the handoff to the implementation workflow, for example by filing it as the implementation issue. Filing the implementation issue, posting downstream comments and moving board cards each need the maintainer's approval, whichever workflow does them (`SKILL.md`, GitHub Writes).

## The ship signal and the release check

The handoff names the project's ship signal: the event that makes the change live, such as the implementation PR merging, a release, or a feature flag reaching everyone. Whoever fires the ship signal runs the release check first: `scripts/open-questions.py blocking docs/product {feature}/{change} --level release` must exit 0 (`SKILL.md`, Release Check). If merging the implementation PR is itself the ship signal, the implementation workflow runs it before that merge.

When the signal fires, a Shipped entry in the feature log records it with its evidence, and canonization follows (`SKILL.md`, Ship Signal and Canonization).

## Where the skill stops

The skill drafts the handoff and stops there. It does not prescribe how implementation runs, and execution plans stay out of Git. The `delivery-engineering` plugin, or whatever workflow the project uses, takes it from there, scoped to the implementation PR. That workflow may hand back a reviewed PR for a human to merge. That is a different handoff, and it is the implementation workflow's own.

Promotion review checks design authority, delta validity and overlap ([promotion-review.md](promotion-review.md)). Implementation review checks the code against the handoff.

## Template

````markdown
# Handoff: {feature}/{change}

<One sentence: what the change does and why.>

Ratified by promotion PR #<n>, merge commit `<merge-sha>`. Read every document below at that commit.

## The ratified change

- PRD: `docs/product/features/{feature}/changes/{change}/PRD.md`
- TRD: `docs/product/features/{feature}/changes/{change}/TRD.md`
- Deltas: `docs/product/features/{feature}/changes/{change}/deltas/<facet>.delta.md`, one per document

## Stories and scenarios

- `docs/product/features/{feature}/changes/{change}/stories/<story>.md`
- `docs/product/features/{feature}/changes/{change}/scenarios/<scenarios>.feature`
- App-local: `apps/{surface}/docs/features/{feature}/scenarios/<scenarios>.feature`, or "none"

## Affected feature spec

- `docs/product/features/{feature}/{feature}-spec.md` and each facet spec the deltas touch

## Foundation documents

- Constitution v<x.y.z>: `docs/product/constitution.md`
- Vision v<x.y.z>: `docs/product/vision.md`

## Boundaries

<The PRD's non-goals and boundaries, as listed in its provenance record.>

## Ship signal

<The project's ship signal.> Before firing it, run `scripts/open-questions.py blocking docs/product {feature}/{change} --level release`; it must exit 0. If merging the implementation PR is the ship signal, run it before that merge.

Open release-level questions:

- <link and question, or "none">

When the signal fires, record it, with its evidence, in a Shipped entry in `docs/product/features/{feature}/log.md`.
````

## Example: a feature's first change

The `shared-calendars` feature has no shipped spec yet. Its first change, `event-invitations`, was ratified by promotion PR #87, so its feature overview is metadata-only and the change's deltas describe the spec to be. The draft, written when the PR merged, waits on one implementation-level question: TRD OQ-1, whether the in-app inbox polls for invitations or the server pushes them. A spike answers it, the answer goes into the TRD, and the row leaves the table. The implementation-level check then exits 0, and with the maintainer's approval the handoff is filed as the implementation issue:

````markdown
# Handoff: shared-calendars/event-invitations

An organizer invites people to an event and sees each response: the first version of shared calendars.

Ratified by promotion PR #87, merge commit `4f2a9c1`. Read every document below at that commit.

## The ratified change

- PRD: `docs/product/features/shared-calendars/changes/event-invitations/PRD.md`
- TRD: `docs/product/features/shared-calendars/changes/event-invitations/TRD.md`
- Deltas: `docs/product/features/shared-calendars/changes/event-invitations/deltas/shared-calendars-spec.delta.md` and `docs/product/features/shared-calendars/changes/event-invitations/deltas/invitations.delta.md`

## Stories and scenarios

- `docs/product/features/shared-calendars/changes/event-invitations/stories/US-001-respond-to-invitation.md`
- `docs/product/features/shared-calendars/changes/event-invitations/scenarios/invitation-responses.feature`
- App-local: none

## Affected feature spec

This is the feature's first change, so there is no shipped spec yet. `docs/product/features/shared-calendars/shared-calendars-spec.md` is metadata-only. The deltas describe the spec to be: the overview delta's `DOCUMENT` entry completes the overview, and the invitations delta's `DOCUMENT` entry and added units, FR-01 and FR-02, write the invitations facet spec.

## Foundation documents

- Constitution v1.0.0: `docs/product/constitution.md`
- Vision v1.0.0: `docs/product/vision.md`

## Boundaries

Reminders are not part of this change.

## Ship signal

Release 3.0 reaching all users. Before widening the release to everyone, run `scripts/open-questions.py blocking docs/product shared-calendars/event-invitations --level release`; it must exit 0.

Open release-level questions:

- `docs/product/features/shared-calendars/changes/event-invitations/PRD.md#oq-1`: Does release 3.0 wait until invitation emails are translated into every supported language?
- `docs/product/open-questions.md#oq-1`: Must invitation emails meet each region's rules for sender addresses before they go out?

When the signal fires, record it, with its evidence, in a Shipped entry in `docs/product/features/shared-calendars/log.md`.
````

The skill's test fixture, `tests/fixtures/handoff/`, holds the bundle as the promotion PR left it, and `tests/lifecycle-review-handoff.bats` runs the send condition on it.
