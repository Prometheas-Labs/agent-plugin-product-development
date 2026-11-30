Feature: Event reminders

  Scenario: A member is reminded before an event
    Given an event on a calendar I share starts at 14:00
    When the reminder time for the event arrives
    Then I get a push notification about the event

  Scenario: The reminder arrives 10 minutes before the event
    Given an event on a calendar I share starts at 14:00
    When it is 13:50
    Then I get the reminder for the event

  Scenario: A declined event sends no reminder
    Given I declined an event on a calendar I share
    When the reminder time for the event arrives
    Then I get no notification about the event

  Scenario: A member without the app is reminded by SMS
    Given I don't have the app installed
    And an event on a calendar I share starts at 14:00
    When the reminder time for the event arrives
    Then I get an SMS about the event
