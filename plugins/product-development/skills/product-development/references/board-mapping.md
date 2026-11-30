# Board Mapping

Load this reference when a project tracks its changes on a board, such as GitHub Projects, Jira or Linear, and you add a change to the board, move its item, or check the board against the repository. It maps change states to a board in terms no service owns. A per-service reference says how to apply it on one service. Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

## The model

The board shows each change's change state. The states, and where each one comes from, are defined in [changes-and-deltas.md](changes-and-deltas.md#change-states); this table repeats them without the OKF column:

| State | Where the change sits | Signal |
|-------|----------------------|--------|
| Idea | `ideas/` | — |
| Shaping | `shaping/{feature}--{change}/` | — |
| In review | `shaping/{feature}--{change}/` | Its promotion PR is open |
| Ratified | `features/{feature}/changes/{change}/` | Its promotion PR merged |
| Shipped | `features/{feature}/changes/{change}/` | A feature-log entry records the ship signal |
| Canonized | `features/{feature}/changes/archive/YYYY-MM-DD-{change}/` | — |
| Dropped | Deleted | A lineage-log entry records the drop and its reason |

An Idea is a document in `ideas/`, not yet a change. When the maintainer moves it to `shaping/`, it becomes a change, and its board item follows it.

Ratified and Shipped share a path: the feature log tells them apart. In review is read from the forge, not the tree. Read paths and log entries from the default branch. A move that sits on an unmerged branch has not happened yet.

## Board moves

An item moves when the repository or the forge records the event, never before:

| Event | Spec state |
|-------|-----------|
| The maintainer asks to track an idea in `ideas/` | Idea |
| The idea, moved to `shaping/{feature}--{change}/`, lands on the default branch | Shaping |
| The change's promotion PR opens, or a closed one reopens | In review |
| The promotion PR closes without merging | Shaping |
| The promotion PR merges | Ratified |
| The feature log's Shipped entry for the change lands on the default branch | Shipped |
| The canonization PR merges, archiving the change to `changes/archive/` | Canonized |
| The PR that deletes the change and adds its Dropped change entry to the lineage log merges | Dropped |

The ship signal alone does not move an item. When the signal fires, record the Shipped entry first (the Ship Signal and Canonization workflow in `SKILL.md`); the item moves once that entry is on the default branch. Until then, the repository says Ratified.

A Shipped change cannot be dropped, so no item moves from Shipped to Dropped.

## Closed promotion PRs

A promotion PR closed without merging returns the change to Shaping: its documents are still in `shaping/{feature}--{change}/`, because a promotion PR opens only once the change is in `shaping/` on the default branch ([ratification.md](ratification.md#1-prepare-the-promotion-pr)). The lineage log, `features/log.md`, gets a "Promotion PR closed without merging" entry saying why. A closed PR can't carry its own entry, so the next commit to the default branch that touches `docs/product/` adds it ([feature-bundles.md](feature-bundles.md#lineage-log)).

If the maintainer drops the change instead, the lineage log gets both entries: the "Promotion PR closed without merging" entry, with the outcome Dropped, and a "Dropped change" entry with the drop's reason and the state when dropped ([feature-bundles.md](feature-bundles.md#lineage-log)). The PR that adds the Dropped change entry also deletes the shaping directory. The item moves to Dropped only once the PR that deletes the shaping directory and adds the Dropped change entry merges; until then it stays at Shaping.

## The repository wins

The repository is the authority: paths, the promotion PR's state, and the feature-log entry that records the ship signal. The board is a view of it, never a source. When the board disagrees, the repository wins:

1. Derive each change's state from the repository, as in [The model](#the-model).
2. Compare it with each item's Spec state. Also look for changes with no item, items that match no change, and changes with more than one item.
3. Report each drift to the maintainer: the item, the board's value, the repository's value and the evidence (a path, a PR or a log entry).
4. Correct the board once the maintainer approves, for each item or for a listed batch.

Never change the repository to match the board. A board value never moves a file, opens, merges or closes a PR, or writes a log entry. If the repository itself looks wrong, such as a change that shipped with no Shipped entry, raise it with the maintainer as repository work, not board work.

Every board write needs the maintainer's approval: adding an item, setting or correcting its Spec state, retitling, archiving or deleting it. Propose each write with its evidence, then wait. No sync bot or automation moves an item on its own.

## One item per change

Each change has one board item, an issue or a draft item, never its promotion PR. The canonization PR and the implementation PRs aren't the change's item either.

- **Title.** The item's title starts with the change's identity, `{feature}/{change}` ([changes-and-deltas.md](changes-and-deltas.md#naming)), such as `shared-calendars/invite-expiry`, so a drift check can match items to changes. An idea's item starts with the idea's ID; when the idea becomes a change, the item is retitled.
- **Field.** A single-select field, "Spec state", holds the state. Its options are the seven states, in the order of [The model](#the-model).
- **Linking PRs.** A promotion PR links the change's issue with plain references, such as `Refs #<n>`, in the PR body and in every commit message, never a closing keyword (`Closes`, `Fixes`, `Resolves`), and with no closing link set on the forge, such as GitHub's Development sidebar. A merged promotion PR means Ratified, not done: closing the issue at ratification would tell the board the work is finished. Check this before the promotion PR merges: when it opens or reopens, and again just before the merge, since commits and links can change in between. A squash merge's commit message counts too. The issue stays open until the change is Canonized or Dropped.

## Spec states only

This mapping covers spec states. Delivery states, such as in progress, in code review or blocked, are out of scope: they belong to the implementation workflow. The two can share a board as separate fields: Spec state for the change, and the implementation workflow's own field for its work. Neither field is derived from the other. A delivery event moves Spec state only through the repository: an implementation PR merging moves the item to Shipped only if the project names that merge as its ship signal, and only once the Shipped entry is recorded.

## Per-service references

| Service | Reference |
|---------|-----------|
| GitHub Projects | [board-mapping-github-projects.md](board-mapping-github-projects.md) |

For a service with no reference here, apply the model directly: one item per change, a single-select field named "Spec state" with the seven options, no service automation that writes it, moves on the events in [Board moves](#board-moves), and drift corrected after the maintainer approves.
