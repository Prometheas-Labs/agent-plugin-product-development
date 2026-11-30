---
type: trd
title: "TRD: working-hours"
description: How working hours will be stored and shown in free/busy.
status: deprecated
---

# TRD: working-hours

**PRD:** [PRD.md](PRD.md)

## Architecture Overview

Working hours will be stored per member as a start and end time with a time zone. The free/busy service will mark the time outside those hours when it builds a member's availability.

## Dependencies

This change adds no packages.

## Files

| Action | Path | Purpose |
|--------|------|---------|
| Create | `src/availability/working-hours.ts` | Store and read a member's working hours |
| Modify | `src/availability/free-busy.ts` | Mark time outside working hours |
| Modify | `src/devices/time-zone.ts` | Move working hours when the device time zone changes |
