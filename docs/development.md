# Development

This document covers marketplace maintenance at the repository root and plugin
package development under `plugins/`. The public README is focused on plugin
consumers.

## Development Environment

This repository includes a pinned Nix dev shell for local validation. The shell
uses a fixed Nixpkgs commit and provides `python313`, `bats`, `jq`, and `node`.
`python313` gives the tests stdlib `tomllib` support without adding a PyPI TOML
parser dependency. `jq` stands in for the `--jq` filters of `gh` in the board-mapping
suite.

With direnv:

```bash
direnv allow
```

Without direnv:

```bash
nix develop
```

## Marketplace Maintenance

Root marketplace files identify the Prometheas Labs marketplace and expose
plugin packages. They should stay metadata-only:

- `.agents/plugins/marketplace.json`
- `.claude-plugin/marketplace.json`
- `.github/plugin/marketplace.json`
- `tests/marketplace-package.bats`

Do not duplicate Product Development methodology in marketplace metadata or
root docs. Methodology belongs in
`plugins/product-development/skills/product-development/`.

## Plugin Package Development

Each plugin package lives under `plugins/<name>/`. Plugin manifests, any command
or agent wrappers, the canonical skill tree, and plugin package tests are
developed from that directory.

The Product Development plugin package lives under
`plugins/product-development/`. It ships shared command wrappers, shared agent
wrappers, and the canonical `product-development` skill tree.

The Delivery Engineering plugin package lives under
`plugins/delivery-engineering/`. It ships the `review-gated-implementation-loop`
skill tree, whose `resources/` directory is an Open Knowledge Format bundle.

When plugin behavior changes, update the canonical skill tree first. Shared
command and agent wrappers should remain thin routing entrypoints.

## Working Files

Agent brainstorming designs and implementation plans stay out of Git. They
describe one piece of work and go stale once it merges. `docs/superpowers/`,
where the brainstorming and writing-plans skills save them by default, is
ignored. Record a decision that should outlast the work in the pull request
description, or in an ADR when it is hard to reverse.

## Installing From A Local Checkout

Use local checkout installs for development. Register the checkout root as the
marketplace, then install each plugin you develop. The commands below install
`product-development@prometheas-labs`. To install another plugin, replace the
plugin name, for example with `delivery-engineering` or `branch-guard`.

### Codex

```bash
codex plugin marketplace add "$PWD"
codex plugin add product-development@prometheas-labs
```

### Claude Code

```bash
claude plugin validate "$PWD"
claude plugin marketplace add --scope project "$PWD"
claude plugin install --scope project product-development@prometheas-labs
```

### GitHub Copilot CLI

```bash
copilot plugin marketplace add "$PWD"
copilot plugin install product-development@prometheas-labs
```

## Initialization Script

The init script scaffolds `docs/product/` from templates:

| Generated file | Contents |
| --- | --- |
| `docs/product/README.md` | Three-tier documentation hierarchy, artifact flow diagram, boundary rule for scenario placement, directory structure reference |
| `docs/product/AGENTS.md` | Agent guidance for organizing product docs, feature workflow checklist, specification evolution conventions |
| `docs/product/ideas/AGENTS.md` | `ideas/` stage guidance: no requirements authority, read only when named or through idea discovery |
| `docs/product/shaping/AGENTS.md` | `shaping/` stage guidance: tentative context for the change being shaped, promotion rule |
| `docs/product/features/AGENTS.md` | `features/` stage guidance: requirements, admitted only by a merged promotion PR |
| `docs/product/open-questions.md` | Product-wide open questions and the generated open-questions index (`scripts/open-questions.py`) |

Files that already exist are never overwritten. Each file renders to a temp
file beside it and is published with a hard link, so a concurrent run or a file
created meanwhile is never replaced, and a failed render leaves nothing behind.
An existing stage directory keeps
its content and gains an `AGENTS.md` only if it has none.

The script inspects the target project before prompting:

| Value | Detection | Fallback |
| --- | --- | --- |
| Project name | `name` field from `package.json` | Directory name |
| Surfaces | Subdirectories under `apps/` | `mobile` |
| Existing features | Subdirectories under `docs/product/features/` | omitted from output |

Surface names are humanized in documentation prose, such as `mobile` becoming
"a phone", `tv` becoming "a TV", and `web` becoming "a browser".

Script options:

```text
./plugins/product-development/skills/product-development/scripts/init.sh <project-root> [options]

Options:
  --project-name NAME                  Project name for headings
  --surfaces "mobile,web,tv"           Comma-separated app surfaces
  --platform-scenario-example TEXT     Example platform-level scenario
  --surface-scenario-example TEXT      Example surface-specific scenario
  --non-interactive                    Use defaults without prompting
  --dry-run                            Preview without writing files
```

When run without options, the script prompts interactively for values it cannot
auto-detect. The scenario examples appear in the boundary rule section and
should reflect the target project's domain.

## Running Tests

Tests check what code does, and `lint-docs.py` checks the format of the
product-development docs. Never write a test that looks for a phrase in a
document: rewording a sentence must not fail anything.

```bash
nix develop -c bats tests/marketplace-package.bats
nix develop -c python3 plugins/product-development/tools/lint-docs.py
nix develop -c bats plugins/product-development/tests/lint-docs.bats
nix develop -c bats plugins/product-development/tests/plugin-package.bats
nix develop -c bats plugins/product-development/skills/product-development/tests/init.bats
nix develop -c bats plugins/product-development/skills/product-development/tests/feature-evolution.bats
nix develop -c bats plugins/product-development/skills/product-development/tests/open-questions.bats
nix develop -c bats plugins/product-development/skills/product-development/tests/board-mapping.bats
nix develop -c bats plugins/product-development/skills/product-development/tests/okf-profile.bats
nix develop -c bats plugins/product-development/skills/product-development/tests/lifecycle-review-handoff.bats
nix develop -c bats plugins/product-development/skills/product-development/tests/canonization.bats
nix develop -c bats plugins/product-development/skills/product-development/tests/feature-tags.bats
nix develop -c bats plugins/product-development/skills/product-development/tests/modernization.bats
nix develop -c bats plugins/product-development/skills/product-development/tests/retrofit.bats
nix develop -c bats plugins/delivery-engineering/tests/plugin-package.bats
nix develop -c bats plugins/okf-bundle/tests/plugin-package.bats
nix develop -c bats plugins/branch-guard/tests
git diff --check
```

## Repository Structure

```text
agent-plugins/
├── README.md
├── CONTEXT-MAP.md            ← points to each plugin's glossary (CONTEXT.md)
├── .agents/plugins/marketplace.json
├── .claude-plugin/marketplace.json
├── .github/plugin/marketplace.json
├── docs/
│   └── adr/                  ← architecture decision records
├── tests/marketplace-package.bats
└── plugins/
    ├── product-development/
    │   ├── plugin.json
    │   ├── package.json
    │   ├── gemini-extension.json
    │   ├── .codex-plugin/plugin.json
    │   ├── .claude-plugin/plugin.json
    │   ├── README.md
    │   ├── agents/shared/
    │   ├── commands/shared/
    │   ├── skills/product-development/
    │   ├── tests/                ← plugin package and docs linter suites
    │   └── tools/lint-docs.py    ← docs linter
    ├── branch-guard/
    │   ├── README.md
    │   ├── hooks/
    │   └── tests/
    ├── okf-bundle/
    │   ├── README.md
    │   ├── skills/okf-bundle/
    │   └── tests/plugin-package.bats
    └── delivery-engineering/
        ├── plugin.json
        ├── package.json
        ├── gemini-extension.json
        ├── .codex-plugin/plugin.json
        ├── .claude-plugin/plugin.json
        ├── README.md
        ├── skills/review-gated-implementation-loop/
        └── tests/plugin-package.bats
```

Reference files are loaded by the agent only when it enters the corresponding
workflow, keeping context focused. Each reference file is named for its
workflow.
