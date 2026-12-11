---
type: prd
title: "PRD: invitation expiry"
description: Invitations to shared-calendar events expire 14 days after they are sent.
status: draft
---

# PRD: invitation expiry

- Feature: shared-calendars
- Change: invite-expiry

## Problem

Invitees leave invitations unanswered for weeks, so organizers cannot plan.

## Open Questions

| ID | Question | Blocking level | Blocks | Resolution | Deferred to | Approval |
|----|----------|----------------|--------|------------|-------------|----------|
| <a name="oq-1"></a>OQ-1 | Is 14 days the right expiry period for every calendar? | design | this change | maintainer decision | — | — |
| <a name="oq-2"></a>OQ-2 | Can an organizer extend an invitation that has expired? | design | this change | maintainer decision | [extend-invitations OQ-1](../shared-calendars--extend-invitations/extend-invitations.md#oq-1) | 2026-11-18, [promotion PR review](https://github.com/example/shared-calendars/pull/12#pullrequestreview-101) |
