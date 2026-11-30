---
type: delta
title: Free/busy delta for working-hours
description: Spec units the working-hours change adds and modifies in free-busy.md.
status: deprecated
---

# Delta: free-busy.md

## ADDED

### FR-03

Section: Requirements

Text:

~~~markdown
### FR-03 Working hours

A member sets the hours of their working day. Others see the time outside those hours as busy.
~~~

### FR-04

Section: Requirements

Text:

~~~markdown
### FR-04 Working hours across time zones

Working hours follow the member's current time zone. When the member's device changes time zone, their working hours move with it.
~~~

### scenarios/working-hours.feature

### stories/US-002-set-working-hours.md

### stories/US-003-working-hours-while-travelling.md

## MODIFIED

### FR-02

Base text:

~~~markdown
### FR-02 Busy blocks

Others see a member's busy times as blocks, without event details.
~~~

New text:

~~~markdown
### FR-02 Busy blocks

Others see a member's busy times as blocks, without event details, and the start and end of the member's working day.
~~~
