# Feature log: shared-calendars

Dated history of the shared-calendars feature and the reasons behind each change, oldest first. Append new entries at the end.

## 2026-09-14 Canonized: first-version

- Outcome: Added FR-03, FR-04 and FR-05, `stories/US-001-respond-to-invitation.md` and `scenarios/invitation-responses.feature`. Nothing deferred.

## 2026-11-02 Ratified: invite-expiry

- Change: [invite-expiry](changes/invite-expiry/)
- Reason: Invitees left invitations unanswered for weeks, so organizers could not plan.

## 2026-11-09 Ratified: decline-with-note

- Change: [decline-with-note](changes/decline-with-note/)
- Reason: Organizers asked why people declined; a note saves a follow-up message.
- Overlap: FR-03 is also modified by invite-expiry. The maintainer ordered invite-expiry first. FR-12 was renumbered to FR-13.

## 2026-11-24 Shipped: invite-expiry

- Ship signal: release 3.4 reached all users.

## 2026-12-08 Shipped: decline-with-note

- Ship signal: release 3.5 reached all users.
