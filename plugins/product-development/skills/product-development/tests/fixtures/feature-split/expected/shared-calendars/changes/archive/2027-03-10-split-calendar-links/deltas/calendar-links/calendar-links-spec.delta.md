---
type: delta
title: Overview delta for split-calendar-links
description: The calendar-links overview as the split-calendar-links change completes it.
status: deprecated
---

# Delta: calendar-links/calendar-links-spec.md

## DOCUMENT

Base text:

~~~markdown
---
type: feature-spec-overview
title: Calendar links
description: Calendar links and the people who open them.
status: stable
tags: []
---

# Calendar links

## History

The feature log, [log.md](log.md), records each change to this feature and its reasons, starting with the split that created it.
~~~

New text:

~~~markdown
---
type: feature-spec-overview
title: Calendar links
description: Calendar links and the people who open them.
status: stable
tags: []
---

# Calendar links

A calendar link shows a calendar to anyone who opens it, without an account.

## Facets

| Facet spec | Covers | Spec-unit prefixes |
|------------|--------|--------------------|
| [Sharing](sharing.md) | How an owner creates and revokes calendar links | FR |

## History

The feature log, [log.md](log.md), records each change to this feature and its reasons, starting with the split that created it. The split's change is archived with the feature it left: [shared-calendars/split-calendar-links](../shared-calendars/changes/archive/2027-03-10-split-calendar-links/).
~~~
