# Traces: US-004
Feature: Calendar links
  A calendar link shows a calendar to anyone who opens it.

  Scenario: Opening a calendar link shows the calendar
    Given an owner has created a link to their calendar
    When I open the link
    Then I see the calendar's events

  Scenario: A revoked link stops working
    Given an owner has revoked a link to their calendar
    When I open the link
    Then I do not see the calendar's events
