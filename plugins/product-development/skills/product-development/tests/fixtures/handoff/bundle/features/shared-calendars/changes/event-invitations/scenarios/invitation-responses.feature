# Traces: US-001
Feature: Invitation responses
  An invitee's response decides whether the event joins their calendar.

  Scenario: Accepting an invitation adds the event to the invitee's calendar
    Given an organizer has invited me to an event
    When I accept the invitation
    Then the event appears in my calendar
