---
type: shaping
title: SMS reminders
description: Reminders by SMS for members without the app, carried forward unbuilt when event-reminders was modernized.
status: draft
x-amends: event-reminders
---

# SMS reminders

## Why this is being shaped

The original event-reminders PRD asked for SMS reminders for members without the app (FR-4, priority Could). It never shipped: the SMS provider contract was not signed. Modernization carried it forward here. It was approved under 0.1.0, and that approval does not carry over: nothing in this document is ratified. The change still needs shaping, a PRD and a TRD, and reaches `features/event-reminders/changes/` only through its own promotion PR.

## Carried-forward items

From the original PRD and TRD, archived in [2026-04-20-initial](../../features/event-reminders/changes/archive/2026-04-20-initial/):

- **FR-4**, as written: "A member without the app installed gets the reminder by SMS." FR-4 stays with the archived PRD as provenance and is never reused, so the draft delta adds the requirement as FR-5, the next free ID.
- **Privacy note** from the PRD: event details stay out of SMS text.
- **Design** from the TRD: an SMS facade beside the push facade, sending only to members without the app, to keep SMS costs down.
- **US-001**, split: its criterion "Without the app installed, I get the reminder by SMS." never shipped. The feature root keeps the shipped story; this change holds `stories/US-001-get-reminded.md` with the criterion added back, tracing to FR-5.
- **Scenario** "A member without the app is reminded by SMS", split the same way: this change holds `scenarios/event-reminders.feature` with the scenario added back.

## Open Questions

| ID | Question | Blocking level | Blocks | Resolution | Deferred to | Approval |
|----|----------|----------------|--------|------------|-------------|----------|
| <a name="oq-1"></a>OQ-1 | Does a member have to agree to SMS reminders before the first one is sent? Moved from [OQ-1 of the archived PRD](../../features/event-reminders/changes/archive/2026-04-20-initial/PRD.md#oq-1). | design | this change | research | — | — |

## Provenance

| Record | What it holds |
|--------|---------------|
| Current artifacts | `reminders.md`, which the draft delta adds FR-5 to; `stories/US-001-get-reminded.md` and `scenarios/event-reminders.feature`, which it revises |
| Affected consumers | none |
| Compatibility constraints | none |
| Decisions | 2026-12-02, the maintainer: carry FR-4 forward unbuilt when event-reminders was modernized |
| Evidence | The original PRD and TRD; the retired implementation plan's note that the SMS provider contract was not signed |
| Rejected alternatives | none yet |
| Non-goals and boundaries | none yet |
