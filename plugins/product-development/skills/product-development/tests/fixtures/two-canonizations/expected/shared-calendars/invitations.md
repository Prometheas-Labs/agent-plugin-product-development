---
type: feature-spec-facet
title: Invitations
description: How an organizer invites people to an event and how invitees respond.
status: stable
tags: [workflow]
---

# Invitations

An organizer invites people to an event on a shared calendar. Each invitee responds, and the organizer sees the responses.

## Requirements

### FR-03 Invitation responses

An invitee can accept or decline an invitation, and can add a note when declining. An accepted invitation adds the event to the invitee's calendar. An expired invitation can no longer be accepted.

### FR-04 Invitation delivery

An invitation is delivered to the invitee by email and in the app.

### FR-05 Response visibility

The organizer sees each invitee's response, with any decline note.

### FR-12 Invitation expiry

An invitation that has no response 14 days after it was sent expires. The organizer is told when an invitation expires.

### FR-13 Decline notes

Only the organizer sees a decline note.
