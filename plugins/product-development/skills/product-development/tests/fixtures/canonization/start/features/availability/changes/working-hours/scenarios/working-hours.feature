# Traces: US-002, US-003
Feature: Working hours
  Others see when a member's working day starts and ends.

  Scenario: Time outside working hours shows as busy
    Given I set my working hours to 09:00 to 17:00
    When another member views my availability for tomorrow
    Then they see me as busy before 09:00 and after 17:00

  Scenario: Working hours follow a time-zone change
    Given I set my working hours to 09:00 to 17:00 in UTC
    And my device changes time zone to UTC+2
    When another member views my availability for tomorrow
    Then they see my working day from 09:00 to 17:00 in UTC+2
