# Stage directories carry authority

The product-development skill files product documents into three stages, `ideas/`, `shaping/` and `features/`, and a document's stage comes from the directory it sits in, not from a status field. Later, a change's state will come from its path in the same way. A status field drifts once code ships unless someone remembers to update it; a path moves in the same pull request as the work, so an agent reading the tree always sees the authority a document has.

## Considered options

- **A `status:` field in front matter.** Rejected: nothing forces it to change when the work moves on, and agents trust whatever it says. A spec marked approved, or a draft never marked approved, misleads every later reader.
- **One directory with a tag per maturity level.** Rejected for the same drift risk, and because agents would have to read every document to learn which ones carry requirements. With stage directories, an `AGENTS.md` per stage tells agents when to read it and when to stay out.

## Consequences

- Promotion is a move. Merging a change's promotion PR ratifies it and moves it into `features/`; the merge is the approval record.
- Code alone never admits a spec to `features/`. Behavior found only in code enters through `shaping/` or `ideas/` and is ratified like any other change.
- The Foundation Gate blocks drafting a PRD, not ideas or shaping, so early intent has a home before the foundation documents exist.
