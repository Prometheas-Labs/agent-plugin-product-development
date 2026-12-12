# Deltas with base text, canonized at ship

The product-development skill describes each feature twice over. The feature spec says what the feature does now and holds shipped behavior only. A change says what one bounded addition or revision will do, including the feature's first version. A change carries deltas: each delta lists the spec units it adds, modifies or removes, named by stable ID (`FR-12`) or as a whole scenario file. A modified or removed unit records its base text, the content the change was written against. The deltas reach the feature spec at canonization, after the change ships, not when it is ratified.

Base text is what makes parallel changes safe. Without it, two changes that edit one requirement can't tell that the other exists, and whichever is applied second overwrites the first. OpenSpec, which uses a similar delta model, documents exactly this failure: the second archive silently drops the first change's edits. Here two checks prevent it. The overlap check, when a promotion PR is prepared and again just before it merges, finds other in-flight changes that touch the same spec units or add a unit with the same ID, so the maintainer can order or combine them. The base check, at canonization and again just before the canonization PR merges, compares each recorded base text with the latest feature spec; if the spec has drifted, the delta is rebased first and the maintainer confirms any change in meaning.

Canonizing at ship keeps the feature spec true. A ratified change that never ships, ships late or ships differently never puts unshipped behavior into the spec.

## Considered options

- **Edit the PRD and TRD in place, with a changelog table.** Rejected: the document can't hold an approved change that hasn't shipped without mixing it into shipped behavior, and history ends up in tables nobody reads.
- **Apply deltas when the change is ratified.** Rejected: the spec would describe behavior that hasn't shipped, and a dropped or deferred requirement would have to be backed out of it.
- **Deltas without base text, as a list of new versions.** Rejected: nothing detects that the spec changed under a delta, so parallel changes overwrite each other silently.
- **Line diffs against the spec.** Rejected: diffs break on unrelated edits and give no unit to reason about. Units with stable IDs survive moves and reformatting.

## Consequences

- Every PRD and TRD describes a change, including the first version. A change record is dated history, so planning tense is correct in it. The feature spec and delta text use durable tense, since canonization applies delta text word for word.
- Spec units need stable IDs, unique within their feature and never reused. Scenario files are units as whole files.
- A change keeps its own stories and scenarios until canonization, so an expectation that hasn't shipped never sits beside shipped ones.
- The archive keeps each change's ratified deltas, so the reason for every spec unit stays traceable to the change that wrote it.
- Each feature's log records ratification, the ship signal and canonization, replacing changelog tables.
