---
type: shaping
title: Repeat tasks on a schedule
description: Write up the shipped recurring-task behavior as the first change of the recurring-tasks feature.
status: draft
---

# Repeat tasks on a schedule

A task can repeat daily, weekly or monthly. When a repeating task is completed, the next one is created with the same title, assignee and checklist, due one interval later. People set the schedule from the task page or with `task repeat`.

This behavior has shipped, but no ratified spec describes it. This change writes it up as the feature's first change, so its promotion PR can admit it to `features/`.

## Provenance

| Record | What it holds |
|--------|---------------|
| Current artifacts | The recurrence service in the API package, the `task repeat` command in the CLI package and the repeat picker in the web app; the public `POST /tasks/{id}/recurrence` endpoint |
| Affected consumers | Web, CLI and API users who set schedules; no external integration reads recurrences |
| Compatibility constraints | Existing schedules keep working; the endpoint's request shape stays as it is |
| Decisions | On 2026-11-26 the maintainer approved the retrofit's scope, which routed this feature to shaping. That approval ratified nothing. |
| Evidence | The OpenSpec spec `openspec/specs/recurring-tasks/spec.md`, which describes daily and weekly schedules; the recurrence tests, which also cover monthly schedules; 14 pull requests scoped `feat(recurrence)` |
| Rejected alternatives | Treating the OpenSpec spec as the requirement: specs in other formats are evidence for shaping, and code alone never admits a spec |
| Non-goals and boundaries | No new schedule types; no change to the recurrence code |
