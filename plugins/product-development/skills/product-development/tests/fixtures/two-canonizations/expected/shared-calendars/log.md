# Feature log: shared-calendars

Dated history of the shared-calendars feature and the reasons behind each change, oldest first. Append new entries at the end.

## 2026-09-14

- **Canonized:** first-version
  - Outcome: Added FR-03, FR-04 and FR-05, `stories/US-001-respond-to-invitation.md` and `scenarios/invitation-responses.feature`. Nothing deferred.

## 2026-11-02

- **Ratified:** invite-expiry
  - Change: invite-expiry
  - Reason: Invitees left invitations unanswered for weeks, so organizers could not plan.
  - Links: Promotion PR #101

## 2026-11-09

- **Ratified:** decline-with-note
  - Change: decline-with-note
  - Reason: Organizers asked why people declined; a note saves a follow-up message.
  - Overlap: FR-03 is also modified by invite-expiry. The maintainer ordered invite-expiry first. FR-12 was renumbered to FR-13.
  - Links: Promotion PR #104

## 2026-11-24

- **Shipped:** invite-expiry
  - Change: invite-expiry
  - Ship signal: release 3.4 reached all users.
  - Evidence: [release 3.4](https://example.com/releases/3.4)

## 2026-11-28

- **Shipped:** decline-with-note
  - Change: decline-with-note
  - Ship signal: release 3.5 reached all users.
  - Evidence: [release 3.5](https://example.com/releases/3.5)

## 2026-12-01

- **Canonized:** invite-expiry
  - Change: [invite-expiry](changes/archive/2026-12-01-invite-expiry/)
  - Outcome: Added FR-12, `stories/US-007-invitation-expiry.md` and `scenarios/invitation-expiry.feature`; modified FR-03. Nothing deferred.

## 2026-12-15

- **Canonized:** decline-with-note
  - Change: [decline-with-note](changes/archive/2026-12-15-decline-with-note/)
  - Outcome: Added FR-13 and `stories/US-008-decline-with-note.md`; modified FR-05 and `scenarios/invitation-responses.feature`. Nothing deferred.
  - Rebased: FR-03 had drifted since ratification, when invite-expiry added "An expired invitation cannot be accepted." The rebased FR-03 keeps that sentence and adds the decline note. The maintainer confirmed the meaning is unchanged.
