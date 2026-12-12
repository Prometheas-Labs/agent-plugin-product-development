# Idea Discovery and Spikes

Load this reference before a design or plan (idea discovery) or when a shaping question needs a prototype to answer it (spikes). Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

## Idea discovery

Ideas have no requirements authority, and agents do not read `docs/product/ideas/` for general context. Idea discovery is the exception: a scoped subagent search for ideas that bear on upcoming work. The main context pays for idea content only when an idea is relevant.

### When to run

- Before Discovery and Design produces a design. Bring the report's questions to the brainstorming session.
- Before implementation starts, so the implementation workflow plans with any idea that bears on the change.

Skip it when `docs/product/ideas/` holds no ideas.

### How to run

Dispatch one subagent. Give it:

- a short summary of the work: the feature, the problem, and the scope of the design or plan
- the path `docs/product/ideas/`
- the report format below

The subagent reads every idea and reports only the ones that bear on the work. The main context does not open idea files itself unless the report names one and the maintainer wants to discuss it.

### Report format

```markdown
| Idea | Relation | Why it matters | Ask the maintainer |
|------|----------|----------------|--------------------|
| `ideas/shared-calendar-reminders.md` | enables | Reminders reuse the invitation's event time | Ship reminders with invitations, or later? |
| `ideas/public-calendars.md` | conflicts | Public calendars assume no invitation step | Do public calendars skip invitations? |
```

Relation is one of `enables`, `conflicts` or `overlaps`. When no idea bears on the work, the report says so in one line.

### Using the report

- Put each question to the maintainer before the design or plan is approved.
- An idea that enables or overlaps the work stays an idea. Only the maintainer moves an idea to `shaping/`; do not fold it into the design on your own.
- The maintainer settles each conflict: change the design, revise or drop the idea, or note the conflict in the shaping document for later.

## Spikes

A spike is a disposable prototype that answers a shaping question.

- Name the question before you start. The spike answers that question and nothing more.
- Keep spike code out of the product's main line: use a throwaway branch or a scratch directory, and delete the code once the question is answered.
- Spike code never admits a spec. Working code is evidence for the shaping document, not a requirement, and nothing reaches `features/` because a spike ran.
- Record the answer in the shaping document that asked the question.

### Decision ledger

When an agent runs a spike unattended, it keeps a decision ledger: an append-only record of the decisions it made, for the maintainer to review.

- The ledger lives with the spike, for example `DECISIONS.md` at the spike's root, never in `docs/product/`.
- Append only. Never edit or delete an entry while the spike runs. To correct an entry, add a new one that names it.
- Record every decision the maintainer would have been asked about if present.

Entry format:

```markdown
## D-003 2026-11-29: Store invitations per calendar, not per user

- Question: How does an invitee see pending invitations across calendars?
- Decision: Keep pending invitations on the calendar and query them by invitee.
- Alternatives: A per-user inbox copied on send.
- Reason: One source of truth; revoking an invitation needs no fan-out.
- Reversible: Yes. An inbox can be added later as a projection.
```

When the spike ends, the maintainer reviews the ledger and every recorded decision moves to one of four destinations:

| The entry is | It moves to |
|--------------|-------------|
| Part of the change's tentative design | The shaping document |
| Hard to reverse, surprising, and the result of a real trade-off | An ADR |
| History or reasoning about a ratified feature | That feature's log |
| A new possibility outside the spike's question | An idea in `ideas/` |

No entry is dropped. A decision the maintainer rejects or reverses still lands, recorded with its reason, usually in the shaping document. Delete the ledger only after every entry has landed in one of these destinations.
