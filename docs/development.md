# Development

This document covers marketplace maintenance at the repository root and plugin
package development under `plugins/`. The public README is focused on plugin
consumers.

## Development Environment

This repository includes a pinned Nix dev shell for local validation. The shell
uses a fixed Nixpkgs commit and provides `python313`, `bats`, and `node`.
`python313` gives the tests stdlib `tomllib` support without adding a PyPI TOML
parser dependency.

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
| `docs/product/features/` | Empty directory ready for the first feature |

Files that already exist are never overwritten.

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

```bash
nix develop -c bats tests/marketplace-package.bats
nix develop -c bats tests/ci-workflow.bats
nix develop -c bats plugins/product-development/tests/plugin-package.bats
nix develop -c bats plugins/product-development/skills/product-development/tests/init.bats
nix develop -c bats plugins/delivery-engineering/tests/plugin-package.bats
nix develop -c bats plugins/okf-bundle/tests/plugin-package.bats
nix develop -c bats plugins/branch-guard/tests
git diff --check
```

### Continuous Integration

`.github/workflows/tests.yml` runs every bats suite above on each pull request,
whatever its base branch, and on each push to `main`. It installs Nix and runs
each suite in its own job with the same `nix develop -c bats <suite>` command,
so CI uses the flake's pinned tool versions and a failing job names its suite.
`git diff --check` runs locally only. A new commit on a pull request cancels
that pull request's running checks; runs for pushes to `main` never cancel or
replace each other.

`tests/ci-workflow.bats` runs in its own `guard` job instead of the matrix, so
an edit to the matrix cannot drop it. When you add a suite, add it to both the
list above and the `suite` matrix in the workflow. `tests/ci-workflow.bats`
fails when the list differs from the guard job's suite plus the matrix, when
this section holds more than one code block, and when the block holds a command
other than `nix develop -c bats <path>` or `git diff --check`. Each suite path
must be a repository-relative `.bats` file, or a directory with `.bats` files
directly inside, and must not start with `-`. Its checks live in
`tests/ci-workflow-check.py`.

The guard also requires the workflow to match `EXPECTED` in
`tests/ci-workflow-check.py` exactly, apart from the suite list and the action
commit SHAs. It compares triggers, concurrency, permissions, the job and its
steps as written instead of interpreting them. Any other change to the
workflow, such as a new trigger setting or step, needs the same change to
`EXPECTED`.

Third-party actions in the workflow are pinned to full commit SHAs, with the
release tag in a trailing comment. To update one, look up the new release's
commit with `gh api repos/<owner>/<action>/commits/<tag> --jq .sha`.

## Repository Structure

```text
agent-plugins/
├── README.md
├── .agents/plugins/marketplace.json
├── .claude-plugin/marketplace.json
├── .github/plugin/marketplace.json
├── .github/workflows/tests.yml
├── docs/
├── tests/
│   ├── ci-workflow-check.py
│   ├── ci-workflow.bats
│   └── marketplace-package.bats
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
    │   └── tests/plugin-package.bats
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
workflow, keeping context focused. The `phase-*` reference filenames remain for
compatibility.
