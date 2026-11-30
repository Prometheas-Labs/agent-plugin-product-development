---
type: trd
title: "TRD: event-invitations"
description: How the first version of shared calendars delivers invitations and records responses.
status: stable
---

# TRD: event-invitations

**Feature:** shared-calendars
**Change:** event-invitations
**PRD:** [PRD.md](PRD.md)
**Created:** 2026-08-06

## Architecture Overview

```
organizer ──► invitation service ──► email sender
                    │            └─► in-app inbox
                    ▼
             response store ──► invitee calendar
```

## Design Rationale

One invitation service owns delivery and responses, so a response always finds the invitation it answers.

## Testing Strategy

- Unit: a response to an unknown invitation is refused.
- Manual: accept an invitation on each surface and see the event in the calendar.

## Open Questions

| ID | Question | Blocking level | Blocks | Resolution | Deferred to | Approval |
|----|----------|----------------|--------|------------|-------------|----------|
| <a name="oq-1"></a>OQ-1 | Does the in-app inbox poll for new invitations, or does the server push them? | implementation | this change | spike | — | — |
