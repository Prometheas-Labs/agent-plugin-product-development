# Traces: US-001
Feature: Free/busy
  Others see when a member is busy, never what the member is doing.

  Scenario: A busy time shows as a block without details
    Given I have an event "Dentist" tomorrow from 10:00 to 11:00
    When another member views my availability for tomorrow
    Then they see me as busy from 10:00 to 11:00
    And they do not see "Dentist"
