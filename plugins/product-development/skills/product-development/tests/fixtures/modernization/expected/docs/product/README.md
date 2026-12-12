# Product Documentation

Product documentation for Shared Calendar lives in a three-tier hierarchy: platform-level specifications that apply across all surfaces, app-level specifications tied to a specific surface's interaction model, and package-level code artifacts (types, schemas, domain models) that carry shared concepts into code.

## Hierarchy

### Platform level (`/docs/product/`)

Product governance and cross-surface specifications. Artifacts here describe what the product does, why, and architectural decisions that apply regardless of surface.

- `constitution.md` — approved, versioned product constitution required before the first PRD
- `vision.md` — approved, versioned north-star product vision required before the first PRD: a six-part core
- `vision-{topic}.md` — vision companion documents, such as experience by surface or business goals, linked from the vision
- `roadmap.md` — the delivery plan: ship order and the conditions each step must meet
- `research/` — dated research notes, such as market context, linked from the documents they support
- `open-questions.md` — product-wide open questions, and the generated index of every open or deferred question
- `ideas/` — early sketches nobody is shaping yet (see [Stages](#stages))
- `shaping/{feature}--{change}/` — one change being worked out: its shaping document and draft PRD, TRD, deltas, stories and scenarios
- `features/{feature}/` — the feature bundle:
  - `{feature}-spec.md` and facet specs — the feature spec: shipped behavior only
  - `stories/`, `scenarios/` — stories and platform-level scenarios (`.feature` files in Gherkin) for shipped behavior
  - `changes/{change}/` — a ratified change waiting to ship or to be canonized: its PRD (what and why), TRD (how), deltas, stories and scenarios
  - `changes/archive/` — canonized changes, kept as history
  - `log.md` — the feature log: dated history and reasons
- `features/log.md` — the lineage log: feature splits, merges and drops, dropped changes, and promotion PRs closed without merging

### App level (`/apps/{surface}/docs/`)

Surface-specific specifications. Artifacts here describe behaviors and interactions that are bound to a specific surface's interaction model.

- `features/{feature}/scenarios/` — surface-specific `.feature` files (e.g., Swiping left on the day view shows the next day), written before the change's promotion PR, which lists them so the maintainer ratifies them with the rest of the change

Step definitions (automation code that implements both platform and surface scenarios) live in each app's test directory, not in `docs/`.

### Package level (`/packages/*/`)

Shared types, schemas, hooks, and domain models. Documentation at this level is code-level: READMEs, JSDoc/TSDoc, and inline documentation. Packages keep one shared domain model in code, so every surface uses the same types and rules.

## Stages

Feature content moves through three stage directories. A document's stage, and so its authority, comes from the directory it sits in, not from a status field.

| Stage | Holds | Agents treat it as |
|-------|-------|--------------------|
| `ideas/` | Early sketches nobody is shaping yet | No requirements authority. Read an idea only when the task names it, or through idea discovery. |
| `shaping/` | Changes being worked out, including draft PRDs and TRDs | Tentative context for work on that feature. ADRs and contracts that a shaping document links keep their own authority. |
| `features/` | Ratified changes and shipped feature specs | Requirements |

- The maintainer moves an idea to `shaping/` when they start shaping it.
- A PRD is drafted in `shaping/`. Merging the change's promotion PR ratifies the change and moves it into `features/{feature}/changes/{change}/`.
- Implementation starts once the change's handoff has been sent. The handoff is sent after ratification, once the implementation-level open-questions check passes for the change. Run the check from the project root: `python3 "<skill-dir>/scripts/open-questions.py" blocking docs/product {feature}/{change} --level implementation`, where `<skill-dir>` is the installed product-development skill's directory. The check passes when the command exits 0. It also fails on an open design-level or `none yet` question that names the change. While feature folders written with version 0.1.0 of the skill await modernization, exit 0 is not enough: `references/open-questions.md` in the installed skill says what else must hold.
- When the change ships, canonization reconciles its deltas with what shipped, applies the reconciled deltas to the feature spec and archives the change. The product-development skill's canonization workflow (`references/canonization.md` in the installed skill) has the steps.
- Code alone never admits a spec to `features/`.
- Each stage directory has an `AGENTS.md` that says when agents read it and when they stay out.

## Artifact flow

Each artifact type references the one above it:

```
Constitution
  ↓
Vision (approved, versioned north star)
  ↓
Idea (ideas/, optional)
  ↓
Shaping document (shaping/, the tentative design)
  ↓
PRD (checks constitution and vision alignment)
  ↓
TRD (references PRD requirements)
  ↓
User Stories (decompose PRD requirements into user-facing narratives)
  ↓
Platform Scenarios (verify stories' acceptance criteria as behavioral contracts)
  ↓
Surface Scenarios (extend with interaction-specific behaviors, written before promotion)
  ↓
Promotion PR (opened with the maintainer's approval, lists the change's app-local scenarios; merge ratifies the change and moves it into features/{feature}/changes/{change}/)
  ↓
Handoff (drafted at ratification, sent once the implementation-level open-questions check passes; implementation starts here)
  ↓
Step Definitions (automate scenarios as executable tests)
  ↓
Ship signal (recorded in the feature log)
  ↓
Canonization (deltas applied to the feature spec; change archived)
```

## Foundation gate

Before the first feature PRD, `docs/product/constitution.md` and `docs/product/vision.md` must exist, be approved, and carry explicit version metadata. If either foundation document is missing, unapproved, or unversioned, complete the Foundation Gate before starting feature requirements.

The Foundation Gate blocks drafting a PRD, not ideas or shaping. Ideas and shaping documents may be written before the foundation documents exist, though the default order is still to establish them first.

When `grill-with-docs` is used, product-domain context may live in `docs/product/CONTEXT.md`; if so, root `CONTEXT-MAP.md` should point to it. `CONTEXT.md` is for glossary and domain language, not requirements. ADRs default to `docs/adr/` unless this repository already uses another ADR convention.

## Boundary rule

A specification belongs at **platform level** if it holds true regardless of whether the user is on a phone.

> "An accepted invitation adds the event to the invitee's calendar."

A specification belongs at **app level** if its language references a surface-specific interaction model.

> "Swiping left on the day view shows the next day."

When in doubt, start at platform level. Move to app level only when the Given/When/Then language cannot be written without referencing a specific interaction model.

## Directory structure

```
docs/product/
├── README.md                 ← this file
├── AGENTS.md                 ← guidance for AI coding agents
├── constitution.md           ← approved, versioned product constitution
├── vision.md                 ← approved, versioned product vision: the core
├── vision-{topic}.md         ← vision companion documents, linked from the vision
├── roadmap.md                ← delivery plan: ship order and conditions
├── research/                 ← research notes, such as market context
├── CONTEXT.md                ← optional product-domain context for grill-with-docs
├── open-questions.md         ← product-wide open questions and the generated index
├── ideas/                    ← early sketches, no requirements authority
│   └── AGENTS.md
├── shaping/                  ← changes being worked out
│   ├── AGENTS.md
│   └── {feature}--{change}/  ← shaping document, draft PRD, TRD, deltas, stories, scenarios
└── features/                 ← ratified changes and shipped specs: requirements
    ├── AGENTS.md
    ├── log.md                ← lineage log
    └── {feature}/
        ├── log.md            ← feature log
        ├── {feature}-spec.md ← feature overview
        ├── {facet}.md        ← facet specs
        ├── stories/          ← stories for shipped behavior
        ├── scenarios/        ← platform-level .feature files for shipped behavior
        └── changes/
            ├── {change}/     ← ratified change: PRD, TRD, deltas/, stories/, scenarios/
            └── archive/      ← canonized changes

apps/{surface}/
├── docs/
│   └── features/
│       └── {feature}/
│           └── scenarios/    ← surface-specific .feature files
└── tests/ or __tests__/
    └── features/
        └── {feature}/
            └── steps/        ← step definitions (all scenarios)
```

## Project notes

Screen designs that scenarios refer to live in `docs/design/`, outside `docs/product/`.
