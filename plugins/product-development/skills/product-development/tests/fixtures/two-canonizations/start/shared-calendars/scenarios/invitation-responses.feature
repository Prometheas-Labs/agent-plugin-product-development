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
