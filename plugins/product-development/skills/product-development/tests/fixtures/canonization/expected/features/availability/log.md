# Feature log: availability

Dated history of the availability feature and the reasons behind each change, oldest first. Append new entries at the end.

## 2026-10-05

- **Canonized:** free-busy-sharing
  - Outcome: Added FR-01 and FR-02, `stories/US-001-share-free-busy.md` and `scenarios/free-busy.feature`. Nothing deferred.

## 2027-01-11

- **Ratified:** tentative-events
  - Change: tentative-events
  - Reason: A member who accepted an event tentatively showed as fully busy, so others avoided times that were likely free.
  - Links: Promotion PR #131

## 2027-01-18

- **Ratified:** working-hours
  - Change: working-hours
  - Reason: Members were invited to meetings late in the evening because free/busy did not show when their working day ends.
  - Overlap: FR-02 is also modified by tentative-events. The maintainer ordered tentative-events first.
  - Links: Promotion PR #135

## 2027-01-25

- **Shipped:** tentative-events
  - Change: tentative-events
  - Ship signal: release 4.2 reached all users.
  - Evidence: [release 4.2](https://example.com/releases/4.2)

## 2027-02-01

- **Canonized:** tentative-events
  - Change: [tentative-events](changes/archive/2027-02-01-tentative-events/)
  - Outcome: Modified FR-02. Nothing deferred.

## 2027-03-01

- **Shipped:** working-hours
  - Change: working-hours
  - Ship signal: release 4.4 reached all users.
  - Evidence: [release 4.4](https://example.com/releases/4.4), which includes implementation PR #148

## 2027-03-08

- **Canonized:** working-hours
  - Change: [working-hours](changes/archive/2027-03-08-working-hours/)
  - Outcome: Added FR-03, `stories/US-002-set-working-hours.md` and the first scenario of `scenarios/working-hours.feature`; modified FR-02.
  - Changed in meaning: FR-03 and the first scenario of `scenarios/working-hours.feature`. Time outside working hours shows as outside working hours, apart from busy blocks, instead of as busy: shown as busy, a member looked booked every evening. The maintainer approved the change in the canonization PR.
  - Deferred: FR-04, `stories/US-003-working-hours-while-travelling.md` and the time-zone scenario of `scenarios/working-hours.feature`, which release 4.4 did not include. They start the shaping item `shaping/availability--travel-time-zones/`.
  - Rebased: FR-02 had drifted since ratification, when tentative-events added "A tentative event shows as a tentative block." The rebased FR-02 keeps that sentence and adds the working day. The maintainer confirmed the meaning is unchanged.
  - Links: canonization PR #152
