# Event Reminders — PRD

**Feature:** Event reminders
**Status:** Implemented
**Created:** 2026-04-20
**Implementation service:** `lib/services/reminders/`

## Problem

Members of a shared calendar miss events that someone else added, because nothing tells them an event is about to start. In a March 2026 survey of 40 small teams that share calendars, 31 said a member had missed a shared event in the past month. Competing shared-calendar apps remind only the person who created the event; reminding every member is where this product sets itself apart.

## Goal

Every member is reminded shortly before each event on a calendar they share.

## User Stories

- **US-001:** As a calendar member, I want a reminder shortly before each event on my calendar, so that I don't miss shared events.

## Requirements

### Functional

| ID | Requirement | Priority |
|----|-------------|----------|
| FR-1 | A member gets a push notification before each event on their calendar. | Must |
| FR-2 | The reminder arrives 30 minutes before the event starts. | Must |
| FR-3 | A member who declined an event gets no reminder for it. | Must |
| FR-4 | A member without the app installed gets the reminder by SMS. | Could |

## Privacy Model

Reminders use the member's device token and, for FR-4, their phone number. Event details stay out of SMS text.

## Success Metrics

| Metric | Target |
|--------|--------|
| Members who report missing a shared event in a month | Below 20% |

## Constitution Alignment

| Principle or Standard | Status | Notes |
|-----------------------|--------|-------|
| Members control their own notifications | PASS | Reminders can be turned off per calendar. |

## Vision Alignment

Matches the vision's promise that no member of a shared calendar is left out.

## Open Questions

| ID | Question | Owner |
|----|----------|-------|
| <a name="oq-1"></a>OQ-1 | Does a member have to agree to SMS reminders before the first one is sent? | Product |

## Changelog

| Date | Change | Rationale |
|------|--------|-----------|
| 2026-05-11 | Added FR-3: no reminders for declined events | Members who declined an event were still reminded, and some turned reminders off altogether. |
| 2026-04-20 | Initial version | — |
