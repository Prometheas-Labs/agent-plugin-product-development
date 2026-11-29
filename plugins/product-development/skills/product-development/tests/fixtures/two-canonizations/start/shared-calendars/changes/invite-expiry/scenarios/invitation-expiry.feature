# Traces: US-007
Feature: Invitation expiry
  An unanswered invitation expires after 14 days.

  Scenario: An unanswered invitation expires after 14 days
    Given an organizer invited me to an event 14 days ago
    And I have not responded
    When the invitation expires
    Then the organizer is told that my invitation expired

  Scenario: An expired invitation can't be accepted
    Given my invitation to an event has expired
    When I try to accept the invitation
    Then the event does not appear in my calendar
