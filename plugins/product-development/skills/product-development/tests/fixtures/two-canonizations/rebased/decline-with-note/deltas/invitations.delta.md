---
type: delta
title: Invitations delta for decline-with-note, rebased
description: The decline-with-note delta rebased onto FR-03 as invite-expiry left it, confirmed by the maintainer.
status: stable
---

# Delta: invitations.md

## ADDED

### FR-13

Section: Requirements

Text:

~~~markdown
### FR-13 Decline notes

Only the organizer sees a decline note.
~~~

### stories/US-008-decline-with-note.md

## MODIFIED

### FR-03

Base text:

~~~markdown
### FR-03 Invitation responses

An invitee can accept or decline an invitation. An accepted invitation adds the event to the invitee's calendar. An expired invitation cannot be accepted.
~~~

New text:

~~~markdown
### FR-03 Invitation responses

An invitee can accept or decline an invitation, and can add a note when declining. An accepted invitation adds the event to the invitee's calendar. An expired invitation cannot be accepted.
~~~

### FR-05

Base text:

~~~markdown
### FR-05 Response visibility

The organizer sees each invitee's response.
~~~

New text:

~~~markdown
### FR-05 Response visibility

The organizer sees each invitee's response, with any decline note.
~~~

### scenarios/invitation-responses.feature

Base text:

~~~gherkin
# Traces: US-001
Feature: Invitation responses
  An invitee's response decides whether the event joins their calendar.

  Scenario: Accepting an invitation adds the event to the invitee's calendar
    Given an organizer has invited me to an event
    When I accept the invitation
    Then the event appears in my calendar
    And the organizer sees my response as accepted

  Scenario: Declining an invitation leaves the invitee's calendar unchanged
    Given an organizer has invited me to an event
    When I decline the invitation
    Then the event does not appear in my calendar
    And the organizer sees my response as declined
~~~
