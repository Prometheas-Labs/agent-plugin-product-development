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
