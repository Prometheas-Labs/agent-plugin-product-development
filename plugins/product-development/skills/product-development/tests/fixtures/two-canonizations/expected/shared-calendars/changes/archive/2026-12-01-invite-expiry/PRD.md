---
type: prd
title: "PRD: invite-expiry"
description: Invitations expire when an invitee does not respond within 14 days.
status: deprecated
---

# PRD: invite-expiry

**Feature:** shared-calendars
**Created:** 2026-10-20

## Problem

Invitees leave invitations unanswered for weeks. Organizers can't tell who is coming, so they can't plan.

## Goal

An organizer knows within 14 days whether each invitee is coming.

## Requirements

| ID | Requirement | Priority |
|----|-------------|----------|
| FR-12 | An invitation with no response 14 days after it was sent will expire, and the organizer will be told. | Must |
| FR-03 | An expired invitation can no longer be accepted. | Must |
