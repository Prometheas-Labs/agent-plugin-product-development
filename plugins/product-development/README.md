# product-development

The Product Development methodology as a portable agent plugin. It guides
features through the product development lifecycle from idea to the
implementation handoff, producing artifacts that feed the next workflow, and
keeps each feature's spec true as its changes ship.

The canonical methodology lives in
`skills/product-development/`. Marketplace manifests and adapter wrappers expose
the plugin; they do not duplicate methodology.

Install it from the marketplace as described in the
[repository README](../../README.md#getting-started).

## What It Does

This plugin guides agents through product artifacts in a deliberate sequence,
with human review gates between each workflow:

```text
Project Setup  ->  Foundation workflow  ->  Discovery and Design  ->  Requirements  ->  User Stories  ->  BDD Scenarios  ->  Promotion  ->  Handoff  ->  Implementation  ->  Canonization
                                                                   |                 |                 |                  |              |
                                                            Design Approval  PRD/TRD Approval   Story Approval    Scenario Approval Ratification
                                                           + Foundation Gate
```

The Foundation workflow contains Product Constitution approval and the Product
Vision workflow. Foundation Gate blocks drafting the first PRD until
constitution is approved and versioned, and vision is approved and versioned.
It does not block ideas or shaping: Discovery and Design can still happen
before the gate passes. Each approval point pauses for review before the agent
proceeds.

Feature content moves through three stage directories under `docs/product/`.
`ideas/` holds early sketches with no requirements authority. `shaping/` holds
changes being worked out, including draft PRDs and TRDs. `features/` holds
ratified changes and shipped feature specs, which are the requirements.
Merging a change's promotion PR ratifies it and moves it into `features/`.
Code alone never admits a spec.

Each feature has a feature bundle in `features/{feature}/`. Its feature spec
describes shipped behavior only. Every PRD and TRD describes a change, including
a feature's first version, and each change carries deltas: the spec units it
adds, modifies or removes, with base text for each one it modifies or removes.
An overlap check and a base check stop two changes to one feature from
silently overwriting each other.

When the project's ship signal fires, such as a release reaching everyone, a
Shipped entry in the feature log records the evidence; the change is Shipped and
waits in `changes/` for canonization. Canonization accounts for each requirement
and scenario as shipped, changed or deferred, with the maintainer's approval for
any change in meaning, runs the base check, applies the deltas as reconciled
with that accounting, and archives the change. The change is then Canonized.
Deferred work becomes a new shaping item.

A team that tracks changes on a board, such as GitHub Projects, gets one item
per change with a "Spec state" field. The repository stays the authority: the
agent reports where the board has drifted and corrects it only with the
maintainer's approval.

When a change is ratified, the skill drafts its handoff to the implementation
workflow and sends it once the implementation-level open-questions check passes
([what passing takes](skills/product-development/references/implementation-handoff.md#when-to-send-it)).
Implementation belongs to that workflow, such as the
[`delivery-engineering`](../delivery-engineering) plugin, or the project's own.
The skill writes no implementation plan: execution plans stay out of Git. It
drafts GitHub writes, such as the implementation issue and comments for
downstream owners, and makes none without the maintainer's approval.

## Start A Product Workflow

After installing the plugin, ask your agent to initialize product docs in the
project you want to work on:

```text
Initialize product documentation for this project
```

The script scaffolds `docs/product/` with a README, agent guidance, and feature
directory. It auto-detects your project name and app surfaces, then asks for
domain-specific examples to customize the boundary rule documentation. Use
`--dry-run` from a local checkout to preview what would be created without
writing files; see `../../docs/development.md#initialization-script`.

After initialization, tell your agent what you want to build. The skill
activates on phrases like "create a feature", "write a PRD", "write user
stories", or "plan a feature".

## Workflow Behavior

During a workflow, the agent will either collaborate in the main conversation or
delegate heavier drafting work to a sub-agent and return the draft for review.

At each gate, you can:

- **Approve**: the agent proceeds to the next workflow.
- **Request changes**: the agent iterates on the current artifact.
- **Reject**: the agent stops and discusses the concern.

## Artifacts Produced

| Workflow | Artifact | Location |
| --- | --- | --- |
| Project Setup | Documentation structure | `docs/product/README.md`, `docs/product/AGENTS.md` |
| Foundation workflow | Constitution | `docs/product/constitution.md`, `docs/product/constitutions/constitution-vX.Y.Z.md` |
| Foundation workflow | Product vision | `docs/product/vision.md`, `docs/product/visions/vision-vX.Y.Z.md` |
| Foundation workflow | Vision companions, delivery plan, research notes | `docs/product/vision-{topic}.md`, `docs/product/roadmap.md`, `docs/product/research/YYYY-MM-DD-{topic}.md` |
| Discovery and Design | Shaping document | `docs/product/shaping/{feature}--{change}/` |
| Requirements | PRD | `docs/product/shaping/{feature}--{change}/PRD.md` |
| Requirements | TRD | `docs/product/shaping/{feature}--{change}/TRD.md` |
| Requirements | Deltas | `docs/product/shaping/{feature}--{change}/deltas/{facet}.delta.md` |
| User Stories | User stories | `docs/product/shaping/{feature}--{change}/stories/*.md` |
| BDD Scenarios | Platform scenarios | `docs/product/shaping/{feature}--{change}/scenarios/*.feature` |
| BDD Scenarios | Surface scenarios | `apps/{surface}/docs/features/{feature}/scenarios/*.feature` |
| Promotion | Ratified change | `docs/product/features/{feature}/changes/{change}/` |
| Handoff | Handoff for the implementation workflow | Not committed; filed as the implementation issue with the maintainer's approval |
| Ship Signal and Canonization | Shipped and Canonized log entries, feature spec, archived change | `docs/product/features/{feature}/` |
| Ship Signal and Canonization | Shaping item for deferred work | `docs/product/shaping/{feature}--{change}/` |
| Any workflow that adds, moves or retitles a document | Generated OKF directory listings (`scripts/okf-profile.py index`) | `docs/product/**/index.md` |

Platform-level artifacts describe what the product does regardless of which app
surface delivers it. Surface-specific artifacts capture behavior tied to a
particular interaction model, such as touch gestures, browser interaction, or
remote control.

## Configuration

Configuration is optional. Without it, the skill runs with human-only gates and
no automated review passes. The promotion review always runs, whatever is
configured.

Config locations:

- User-level: `~/.config/prometheas-product-development-skill/`
- Project-level: `$PROJECT_ROOT/.config/prometheas-product-development-skill/`

Project-level settings override user-level settings.

Example `settings.toml`:

```toml
[review_gates.requirements]
reviews = ["constitution-check"]

[review_gates.user_stories]
reviews = ["traceability-audit"]

[review_gates.bdd_scenarios]
reviews = ["traceability-audit", "coderabbit:review"]

[workflows]
use_subagents = true
```

Available review types:

| Review | What it checks |
| --- | --- |
| `constitution-check` | PRD/TRD alignment with project governance principles |
| `traceability-audit` | Every functional requirement is covered by a story; every story by a scenario |
| `coderabbit:review` | General document quality via CodeRabbit |
| Any skill name | Runs the named skill as a review pass |

Project-specific `AGENTS.md` guidance can add review context:

```markdown
## Review Context
When reviewing PRDs, pay attention to privacy implications.
Our default stance is zero tracking unless explicitly justified.

## Requirements Notes
All TRDs must follow the vendor-agnostic facade pattern.
```

## Specification Evolution

Product specs evolve through ratified changes:

- The feature spec describes shipped behavior in durable tense and changes only
  when a shipped change is canonized into it.
- A change to requirements, stories or scenarios is drafted in `shaping/` and
  ratified by a promotion PR, like a new feature. Only edits that don't change
  meaning (typos, links, clarifications) go directly into ratified documents.
- A change's PRD and TRD are its dated record, so planning tense is fine in
  them. They have no changelog: each feature's `log.md` records its history and
  reasons, and `features/log.md` records feature splits, merges and drops.
- A change keeps its own stories and platform-level scenarios until
  canonization moves or writes each file to the feature root,
  [as its outcome says](skills/product-development/references/changes-and-deltas.md#reconciling-at-canonization).
  A deferred file stays with the archived change.
- App-local scenarios stay in their app. The promotion PR edits them in place,
  and the deltas
  [account for them separately](skills/product-development/references/changes-and-deltas.md#app-local-scenario-files).
- BDD scenarios are living and self-verifying; when behavior changes, scenarios
  update and the test suite validates the spec.
- Governance docs such as constitution and vision are never edited after
  approval; a new version supersedes the old one.

A change that would replace most of a feature's spec units is a fundamental
change: its deltas replace them, or it is a feature split, merge or drop
recorded in the lineage log.
