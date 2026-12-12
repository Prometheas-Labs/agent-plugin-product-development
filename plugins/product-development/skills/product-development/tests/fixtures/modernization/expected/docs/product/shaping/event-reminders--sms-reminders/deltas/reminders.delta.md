---
type: delta
title: Reminders delta for sms-reminders
description: Spec units the sms-reminders change adds in reminders.md, and the story and scenario file it revises.
status: draft
---

# Delta: reminders.md

## ADDED

### FR-5

Section: Requirements

Text:

~~~markdown
### FR-5 SMS reminders

A member without the app installed gets the reminder by SMS. Event details stay out of the SMS text.
~~~

## MODIFIED

### stories/US-001-get-reminded.md

Base text:

~~~markdown
---
type: story
title: "US-001: Get reminded before an event"
description: A calendar member is reminded before each event on their calendar.
status: stable
---

# US-001: Get reminded before an event

**PRD Requirement:** FR-1, FR-2, FR-3

## Story

As a calendar member,
I want a reminder shortly before each event on my calendar,
so that I don't miss shared events.

## Acceptance Criteria

- [x] I get a push notification before each event on my calendar.
- [x] The reminder arrives 10 minutes before the event starts.
- [x] I get no reminder for an event I declined.
~~~

### scenarios/event-reminders.feature

Base text:

~~~gherkin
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
~~~
