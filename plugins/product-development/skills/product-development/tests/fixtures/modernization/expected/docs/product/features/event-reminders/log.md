# Feature log: event-reminders

Dated history of the event-reminders feature and the reasons behind each change, oldest first. Append new entries at the end.

## 2026-04-20

- **Recorded in 0.1.0:** Initial version
  - Document: PRD changelog, [archived](changes/archive/2026-04-20-initial/PRD.md)
- **Recorded in 0.1.0:** Initial version
  - Document: TRD changelog, [archived](changes/archive/2026-04-20-initial/TRD.md)

## 2026-05-11

- **Recorded in 0.1.0:** Added FR-3: no reminders for declined events
  - Document: PRD changelog, [archived](changes/archive/2026-04-20-initial/PRD.md)
  - Reason: Members who declined an event were still reminded, and some turned reminders off altogether.
- **Recorded in 0.1.0:** Scheduler skips declined events (FR-3)
  - Document: TRD changelog, [archived](changes/archive/2026-04-20-initial/TRD.md)
  - Reason: Follows the PRD change that added FR-3.

## 2026-12-02

- **Decision:** FR-2 reminder lead time
  - Mismatch: The original PRD says the reminder arrives 30 minutes before the event starts; the shipped code sends it 10 minutes before.
  - Ruling: The code is right. FR-2, `US-001` and the lead-time scenario state the 10-minute lead time.
  - Reason: In a usability test on 2026-04-28, five of six testers had forgotten a reminder that arrived 30 minutes ahead by the time the event started.
  - Ruled by: the maintainer, in modernization PR #160
- **Modernized:** event-reminders
  - Archive: [2026-04-20-initial](changes/archive/2026-04-20-initial/), the original PRD and TRD, byte for byte and without front matter
  - Feature spec: FR-1, FR-2 and FR-3 in `reminders.md`, derived from the shipped code and the original documents; `stories/US-001-get-reminded.md` and `scenarios/event-reminders.feature` at the feature root, with the FR-2 ruling applied and without the SMS criterion and scenario
  - Carried forward: FR-4, SMS reminders, never shipped, with the SMS criterion of `US-001` and the SMS scenario. It starts the change `shaping/event-reminders--sms-reminders/`; its approval under 0.1.0 does not carry over.
  - Open questions: the PRD's OQ-1, on SMS consent, moved to the shaping document as its OQ-1; the link from `US-001` was rebased
  - Research: the March 2026 survey and the comparison with competing apps went to `research/2026-03-16-reminder-survey.md`
  - Retired: `docs/plans/2026-04-22-event-reminders.md`, once its lead-time finding was in the FR-2 decision and its SMS note in the shaping document. The maintainer approved the retirement in modernization PR #160.
  - Links: modernization PR #160
