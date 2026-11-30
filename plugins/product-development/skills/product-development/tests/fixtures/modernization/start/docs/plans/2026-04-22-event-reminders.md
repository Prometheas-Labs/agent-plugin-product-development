# Event Reminders Implementation Plan

**Goal:** Build the reminder scheduler and push delivery from the event-reminders PRD and TRD.

## Task 1: Reminder times

- Create `src/reminders/schedule.ts` with the lead time and `reminderTime()`.
- Test: an event at 14:00 gets a reminder at the lead time before it.

## Task 2: Push delivery

- Send each due reminder through the push facade.
- Test: a due reminder reaches the push facade once.

## Task 3: Lead time

- Usability test on 2026-04-28: five of six testers had forgotten a reminder that arrived 30 minutes ahead by the time the event started. Lead time set to 10 minutes.

## Task 4: SMS delivery

- Not started. The SMS provider contract was not signed, so FR-4 waits.
