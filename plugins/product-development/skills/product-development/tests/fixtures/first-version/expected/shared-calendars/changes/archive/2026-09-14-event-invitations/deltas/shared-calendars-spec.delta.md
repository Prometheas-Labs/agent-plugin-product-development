---
type: delta
title: Overview delta for event-invitations
description: The shared-calendars overview as the event-invitations change completes it.
status: deprecated
---

# Delta: shared-calendars-spec.md

## DOCUMENT

Base text:

~~~markdown
---
type: feature-spec-overview
title: Shared calendars
description: Shared calendars and invitations to their events.
status: stable
tags: []
---

# Shared calendars

## History

The feature log, [log.md](log.md), records each change to this feature and its reasons. Canonized changes are kept in [changes/archive/](changes/archive/).
~~~

New text:

~~~markdown
---
type: feature-spec-overview
title: Shared calendars
description: Shared calendars and invitations to their events.
status: stable
tags: []
---

# Shared calendars

A shared calendar lets a group plan events together. An organizer invites people to an event, each invitee's response decides whether the event joins their calendar, and invitees who accept are reminded before it starts.

## Facets

| Facet spec | Covers | Spec-unit prefixes |
|------------|--------|--------------------|
| [Invitations](invitations.md) | How an organizer invites people and how invitees respond | FR |
| [Reminders](reminders.md) | How invitees who accepted are reminded of the event | FR |

## Stories and scenarios

- Stories: [stories/](stories/)
- Platform-level scenarios: [scenarios/](scenarios/)

## History

The feature log, [log.md](log.md), records each change to this feature and its reasons. Canonized changes are kept in [changes/archive/](changes/archive/).
~~~
