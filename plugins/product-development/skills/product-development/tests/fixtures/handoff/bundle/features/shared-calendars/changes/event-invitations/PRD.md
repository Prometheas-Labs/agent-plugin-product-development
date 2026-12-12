---
type: prd
title: "PRD: event-invitations"
description: "The first version of shared calendars: invitations to events and responses to them."
status: stable
---

# PRD: event-invitations

**Feature:** shared-calendars
**Change:** event-invitations
**Created:** 2026-08-03

## Problem

A group that plans events together has no shared place to invite people and see who is coming.

## Goal

An organizer invites people to an event and sees each response.

## Requirements

| ID | Requirement | Priority |
|----|-------------|----------|
| FR-01 | An invitee will be able to accept or decline an invitation. | Must |
| FR-02 | Invitations will be delivered by email and in the app. | Must |

## Constitution Alignment

| Principle | Result |
|-----------|--------|
| Constitution v1.0.0, Principle I (Invitees control their calendars) | PASS: nothing joins a calendar until the invitee accepts |

## Vision Alignment

Matches vision v1.0.0: groups plan events together in one shared place.

## Open Questions

| ID | Question | Blocking level | Blocks | Resolution | Deferred to | Approval |
|----|----------|----------------|--------|------------|-------------|----------|
| <a name="oq-1"></a>OQ-1 | Does release 3.0 wait until invitation emails are translated into every supported language? | release | this change | maintainer decision | — | — |
