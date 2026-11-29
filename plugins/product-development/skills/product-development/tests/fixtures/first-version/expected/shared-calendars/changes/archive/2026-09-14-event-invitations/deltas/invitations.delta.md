---
type: delta
title: Invitations delta for event-invitations
description: The invitations facet spec the event-invitations change writes, and its units.
status: deprecated
---

# Delta: invitations.md

## DOCUMENT

Text:

~~~markdown
---
type: feature-spec-facet
title: Invitations
description: How an organizer invites people to an event and how invitees respond.
status: stable
tags: [workflow]
---

# Invitations

An organizer invites people to an event on a shared calendar. Each invitee responds, and the organizer sees the responses.
~~~

## ADDED

### FR-01

Section: Requirements

Text:

~~~markdown
### FR-01 Invitation responses

An invitee can accept or decline an invitation. An accepted invitation adds the event to the invitee's calendar.
~~~

### FR-02

Section: Requirements

Text:

~~~markdown
### FR-02 Invitation delivery

An invitation is delivered to the invitee by email and in the app.
~~~

### stories/US-001-respond-to-invitation.md

### scenarios/invitation-responses.feature
