# Traces: US-002
Feature: Working hours
  Others see when a member's working day starts and ends.

  Scenario: Time outside working hours shows as outside working hours
    Given I set my working hours to 09:00 to 17:00
    When another member views my availability for tomorrow
    Then they see me as outside working hours before 09:00 and after 17:00
    And they see that time apart from my busy blocks
