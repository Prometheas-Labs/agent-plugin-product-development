---
type: trd
title: "TRD: decline-with-note"
description: How decline notes will be built.
status: deprecated
---

# TRD: decline-with-note

**PRD:** [PRD.md](PRD.md)

## Architecture Overview

The decline response will carry an optional note, stored with the response and returned only to the organizer.

## Dependencies

This change adds no packages.

## Files

| Action | Path | Purpose |
|--------|------|---------|
| Modify | `src/invitations/respond.ts` | Accept an optional note on decline |
| Modify | `src/invitations/responses-view.ts` | Show the note to the organizer only |
