---
type: trd
title: "TRD: invite-expiry"
description: How invitation expiry will be built.
status: deprecated
---

# TRD: invite-expiry

**PRD:** [PRD.md](PRD.md)

## Architecture Overview

A daily job will mark invitations older than 14 days with no response as expired and queue a notice to the organizer.

## Dependencies

This change adds no packages.

## Files

| Action | Path | Purpose |
|--------|------|---------|
| Create | `src/invitations/expire-invitations.ts` | Daily expiry job |
| Modify | `src/invitations/respond.ts` | Reject responses to expired invitations |
