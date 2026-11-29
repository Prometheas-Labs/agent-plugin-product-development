---
type: delta
title: Invitations delta for invite-expiry
description: Spec units the invite-expiry change adds and modifies in invitations.md.
status: deprecated
---

# Delta: invitations.md

## ADDED

### FR-12

Section: Requirements

Text:

~~~markdown
### FR-12 Invitation expiry

An invitation that has no response 14 days after it was sent expires. The organizer is told when an invitation expires.
~~~

### scenarios/invitation-expiry.feature

### stories/US-007-invitation-expiry.md

## MODIFIED

### FR-03

Base text:

~~~markdown
### FR-03 Invitation responses

An invitee can accept or decline an invitation. An accepted invitation adds the event to the invitee's calendar.
~~~

New text:

~~~markdown
### FR-03 Invitation responses

An invitee can accept or decline an invitation. An accepted invitation adds the event to the invitee's calendar. An expired invitation cannot be accepted.
~~~
