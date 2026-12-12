# Event Reminders — TRD

**Feature:** Event reminders
**Status:** Implemented
**Created:** 2026-04-20
**Implementation service:** `lib/services/reminders/`

## Architecture Overview

```
event store ──▶ reminder scheduler ──▶ push facade ──▶ push provider
                        │
                        └────────────▶ SMS facade ───▶ SMS provider (FR-4)
```

## Design Rationale

The scheduler computes each reminder time from the event's start and the lead time, and skips members whose response is declined. Delivery goes through vendor-agnostic facades, so the push and SMS providers can change without touching the scheduler.

## Files

| Action | Path | Purpose |
|--------|------|---------|
| Create | `src/reminders/schedule.ts` | Reminder times, response filter and channels |
| Create | `src/reminders/sms.ts` | SMS facade for FR-4 |

## Testing Strategy

Unit tests cover the reminder time for an event, the declined-response filter and the channel choice.

## Risks and Mitigations

| Risk | Likelihood | Impact | Mitigation |
|------|-----------|--------|------------|
| SMS costs grow with calendar size | Medium | Medium | Send SMS only to members without the app |

SMS consent is still open: [PRD OQ-1](PRD.md#oq-1).

## Changelog

| Date | Change | Rationale |
|------|--------|-----------|
| 2026-05-11 | Scheduler skips declined events (FR-3) | Follows the PRD change that added FR-3. |
| 2026-04-20 | Initial version | — |
