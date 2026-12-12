# Traces: US-001
Feature: Event reminders
  An invitee who accepted an invitation is reminded before the event.

  Scenario: An accepted invitation brings a reminder an hour before the event
    Given I accepted an invitation to an event
    When the event is one hour away
    Then I receive a reminder
