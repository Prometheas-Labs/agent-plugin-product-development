---
type: delta
title: Free/busy delta for working-hours, reconciled
description: The working-hours delta as reconciled at canonization, with FR-03 as approved, deferred units left out and FR-02 rebased.
status: stable
---

# Delta: free-busy.md

## ADDED

### FR-03

Section: Requirements

Text:

~~~markdown
### FR-03 Working hours

A member sets the hours of their working day. Others see the time outside those hours as outside working hours, shown apart from busy blocks.
~~~

### scenarios/working-hours.feature

Text:

~~~gherkin
# Traces: US-002
Feature: Working hours
  Others see when a member's working day starts and ends.

  Scenario: Time outside working hours shows as outside working hours
    Given I set my working hours to 09:00 to 17:00
    When another member views my availability for tomorrow
    Then they see me as outside working hours before 09:00 and after 17:00
    And they see that time apart from my busy blocks
~~~

### stories/US-002-set-working-hours.md

## MODIFIED

### FR-02

Base text:

~~~markdown
### FR-02 Busy blocks

Others see a member's busy times as blocks, without event details. A tentative event shows as a tentative block.
~~~

New text:

~~~markdown
### FR-02 Busy blocks

Others see a member's busy times as blocks, without event details, and the start and end of the member's working day. A tentative event shows as a tentative block.
~~~
