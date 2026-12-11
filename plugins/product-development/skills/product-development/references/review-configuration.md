# Review Configuration

Load this reference when you set up or change the automated review passes that run at a gate, or when you need to know which passes a gate runs. Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

## Review passes

Review passes are optional automated checks that run at a gate before human review. Their findings go into what the agent presents to the human; they never replace the human's approval. Examples:

- **Constitution alignment check** — verify the PRD satisfies all governance principles
- **Promotion review** — review the promotion PR against [promotion-review.md](promotion-review.md), with the `spec-reviewer` agent where the harness has one
- **Traceability audit** — verify every FR-* is covered by a story, and every story by a scenario
- **Code review agent** — run a review skill (e.g., `coderabbit:review`) against the artifacts
- **Custom review prompt** — project-specific review instructions from `AGENTS.md`

If no review passes are configured for a gate, the gate is human-only.

The settings only choose which automated passes assist at a gate. They never make the promotion review optional: every promotion PR is reviewed against the checklist in [promotion-review.md](promotion-review.md), whatever is configured ([ratification.md](ratification.md#1-prepare-the-promotion-pr)).

## Where configuration lives

Configuration lives in two locations, with project-level overriding user-level:

- **User-level:** `~/.config/prometheas-product-development-skill/`
- **Project-level:** `$PROJECT_ROOT/.config/prometheas-product-development-skill/`

### settings.toml

Declarative, structured configuration for what runs where:

```toml
[review_gates.requirements]
reviews = ["constitution-check"]

[review_gates.user_stories]
reviews = ["traceability-audit"]

[review_gates.bdd_scenarios]
reviews = ["traceability-audit", "coderabbit:review"]

[workflows]
use_subagents = true      # Delegate heavy writing to sub-agents
```

### AGENTS.md

Natural language instructions that review agents receive as context. Use this for nuanced, project-specific guidance that doesn't fit structured config:

```markdown
## Review Context
When reviewing PRDs, ensure constitution alignment with particular
attention to Principle II (Privacy).

## Requirements Notes
All TRDs must follow the vendor-agnostic facade pattern.
```

### Merge behavior

Project-level `settings.toml` overrides user-level per-key. Project-level `AGENTS.md` is appended after user-level `AGENTS.md`, so project-specific instructions take precedence in context.

### No configuration

If neither config location exists, the skill runs with defaults: human-only gates, no automated review passes, sub-agents used at the agent's discretion based on context size. The promotion review still runs.
