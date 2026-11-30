Feature: Event reminders

  Scenario: A member is reminded before an event
    Given an event on a calendar I share starts at 14:00
    When the reminder time for the event arrives
    Then I get a push notification about the event

  Scenario: A declined event sends no reminder
    Given I declined an event on a calendar I share
    When the reminder time for the event arrives
    Then I get no notification about the event
