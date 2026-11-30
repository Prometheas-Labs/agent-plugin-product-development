---
type: shaping
title: Working hours across time zones
description: Working hours that follow a member's time zone, deferred when working-hours was canonized.
status: draft
x-amends: availability
---

# Working hours across time zones

## Why this is being shaped

The change `availability/working-hours` was canonized on 2027-03-08 without its time-zone behavior, which release 4.4 did not include. Canonization deferred it here. Nothing in this document is ratified: the deferred items need shaping, a PRD, a TRD and deltas against the feature spec as it now stands, and a promotion PR of their own.

## Deferred items

From the archived change, [working-hours](../../features/availability/changes/archive/2027-03-08-working-hours/):

- **FR-04 Working hours across time zones**, as ratified: "Working hours follow the member's current time zone. When the member's device changes time zone, their working hours move with it." FR-04 stays with the archived change as provenance and is never reused; when this change's delta is drafted, the requirement takes the next free ID.
- **Story** `stories/US-003-working-hours-while-travelling.md`, copied here unchanged apart from its status.
- **Scenario** "Working hours follow a time-zone change", from `scenarios/working-hours.feature` in the archived change. The feature root now holds that file with only its shipped scenario, so this change revises it there:

  ```gherkin
  Scenario: Working hours follow a time-zone change
    Given I set my working hours to 09:00 to 17:00 in UTC
    And my device changes time zone to UTC+2
    When another member views my availability for tomorrow
    Then they see my working day from 09:00 to 17:00 in UTC+2
  ```

## Provenance

| Record | What it holds |
|--------|---------------|
| Current artifacts | `free-busy.md` FR-02 and FR-03; `scenarios/working-hours.feature` at the feature root |
| Affected consumers | none |
| Compatibility constraints | none |
| Decisions | 2027-03-08, the maintainer: defer the time-zone behavior at canonization of working-hours |
| Evidence | The Canonized entry for working-hours in the feature log; release 4.4 |
| Rejected alternatives | none yet |
| Non-goals and boundaries | none yet |
