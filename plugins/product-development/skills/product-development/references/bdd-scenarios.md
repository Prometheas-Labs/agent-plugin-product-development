# BDD Scenarios

Scenarios are **living + self-verifying** artifacts (see `docs/METHODOLOGY.md`). They are tied to automated tests via step definitions. When behavior changes, the scenario is updated and the test suite validates that the specification matches reality. A failing scenario means the spec and the implementation have diverged.

## Inputs

- User stories at `docs/product/shaping/{feature}--{change}/stories/` while the change is drafted
- TRD at `docs/product/shaping/{feature}--{change}/TRD.md` (for technical context on what is feasible)
- For an existing feature, also read its feature spec and the scenarios of shipped behavior in `docs/product/features/{feature}/scenarios/`
- Approved, versioned product constitution at `docs/product/constitution.md`
- Approved, versioned product vision at `docs/product/vision.md`

A writing sub-agent receives these inputs and this reference, and returns the `.feature` files written to disk.

## Output Locations

**Platform-level scenarios** (surface-neutral behavioral contracts):
Platform-level scenarios are drafted with their change in `shaping/` and move with it into `docs/product/features/{feature}/changes/{change}/scenarios/` when the promotion PR merges. They stay in the change until it is canonized. The feature root, `docs/product/features/{feature}/scenarios/`, holds only scenarios of shipped behavior.

Canonization moves a file that shipped as ratified to the feature root. When the file changed, was rebased or shipped only in part, canonization writes the text from its reconciled delta entry there instead, and the change's own file stays in the archived change. A deferred file stays there too ([Reconciling at canonization](changes-and-deltas.md#reconciling-at-canonization)).

Every platform-level scenario file the change adds or revises is a whole-file unit with its own entry in the change's deltas: `ADDED` for a file new to the feature root, `MODIFIED` for a revised one, with the shipped file as base text. To revise a shipped scenario file, put the new version in the change's `scenarios/` under the same name. A scenario file is one spec unit, so the overlap and base checks catch two changes that revise it at once. See `references/changes-and-deltas.md`.

```
docs/product/shaping/{feature}--{change}/scenarios/
├── {story-or-behavior-name}.feature
└── ...
```

**Surface-specific scenarios** (bound to an interaction model):
```
apps/{surface}/docs/features/{feature}/scenarios/
├── {interaction-name}.feature
└── ...
```

Write surface-specific scenarios with the change, before promotion. The change accounts for app-local scenario files separately ([changes-and-deltas.md](changes-and-deltas.md#app-local-scenario-files)):

- The `## App-local scenario files` section of the relevant delta lists each one the change adds or changes, with the file's base text when it existed before the change.
- The promotion PR lists them too.

**Step definitions** (test automation, always app-local):
```
apps/{surface}/tests/features/{feature}/steps/
├── {scenario-name}.steps.ts
└── ...
```

## Boundary Rule

A scenario belongs at **platform level** if its Given/When/Then language holds true regardless of surface. The words should not reference any specific input mechanism, UI widget, or device capability.

> "Given an invitee has accepted an invitation, When the organizer moves the event, Then the event shows the new time in the invitee's calendar"

A scenario belongs at **app level** if its language references a surface-specific interaction model.

> "Given I am on the day view for Monday, When I swipe left, Then the day view shows Tuesday"

**When in doubt:** Write it at platform level. Move to app level only when the scenario cannot be expressed without surface-specific language.

## Gherkin Conventions

### File naming

Use lowercase kebab-case matching the behavior being tested:
- `invitation-acceptance.feature`
- `event-reschedule-sync.feature`
- `day-view-swipe-navigation.feature` (surface-specific)

### Feature block

```gherkin
Feature: {Feature name from PRD}
  {One-line description of the behavioral contract}

  Background:
    Given {common preconditions shared across scenarios}

  Scenario: {Specific behavior being verified}
    Given {context}
    When {action}
    Then {observable outcome}
```

### Writing guidelines

- **One behavior per scenario.** A scenario tests one thing. If there are multiple Then clauses, consider whether they are really separate behaviors.
- **Use domain language, not implementation language.** "the invitee accepts the invitation" not "acceptInvitation(eventId) is called."
- **Avoid UI details in platform scenarios.** "the invitee accepts the invitation" not "the invitee taps the Accept button." UI details belong in surface-specific scenarios.
- **Acceptance criteria map to scenarios.** Each acceptance criterion from a user story should have at least one corresponding scenario.
- **Tag surface-specific scenarios.** Use `@mobile`, `@tv`, `@web` tags at the Feature or Scenario level for surface-specific files.
- **Preserve foundation constraints.** Add scenario coverage for constitutional behaviors when relevant, and do not weaken `MUST` or `MUST NOT` language.
- **Preserve vision intent.** Scenario language should continue to reflect the approved vision's spirit, who it is for and the problems it solves, and the surface expectations in its companion documents.

### Example: Platform-level scenario

```gherkin
Feature: Invitation responses
  An invitee's response decides whether the event joins their calendar.

  Scenario: Accepting an invitation adds the event to the invitee's calendar
    Given an organizer has invited me to an event
    When I accept the invitation
    Then the event appears in my calendar
    And the organizer sees my response as accepted

  Scenario: Declining an invitation leaves the invitee's calendar unchanged
    Given an organizer has invited me to an event
    When I decline the invitation
    Then the event does not appear in my calendar
    And the organizer sees my response as declined
```

### Example: Surface-specific scenario

```gherkin
@mobile
Feature: Day view swipe navigation
  Phone users move between days with a swipe gesture.

  Scenario: Swipe left shows the next day
    Given I am on the day view for Monday
    And Tuesday has two events
    When I swipe left
    Then the day view shows Tuesday
    And Tuesday's two events are listed
```

## Traceability

Each `.feature` file should trace back to the user stories it verifies. Include a comment at the top of the file:

```gherkin
# Traces: US-001, US-003
Feature: ...
```

This makes it possible to audit which stories have scenario coverage and which do not.

## Quality Criteria

Scenarios are ready for Promotion when the criteria below hold. Implementation starts only after the promotion PR merges and the handoff is sent.

Criteria:
- Every user story acceptance criterion has at least one corresponding scenario
- Platform-level and surface-specific scenarios are filed in the correct locations
- Scenarios use domain language, not implementation language
- Each scenario tests one behavior
- Surface-specific scenarios are tagged with the surface name
- Constitutional behaviors have coverage where relevant, and scenarios do not conflict with approved vision intent
