---
type: delta
title: calendar-links sharing delta for absorb-calendar-links
description: Spec units the absorb-calendar-links change removes from calendar-links/sharing.md.
status: deprecated
---

# Delta: calendar-links/sharing.md

## REMOVED

### FR-01

Base text:

~~~markdown
### FR-01 Calendar links

An owner creates a link that shows the calendar to anyone who opens it.
~~~

### FR-02

Base text:

~~~markdown
### FR-02 Link revocation

An owner revokes a calendar link, and the link stops working at once.
~~~

### FR-09

Base text:

~~~markdown
### FR-09 Link expiry

A calendar link stops working 30 days after it was created unless its owner renews it.
~~~

### scenarios/calendar-links.feature

Base text:

~~~gherkin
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
~~~
