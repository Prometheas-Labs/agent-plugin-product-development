# OKF Profile

Load this reference when you create, move or check a document under `docs/product/`, regenerate its indexes, or run the profile checks. It is the skill's profile of Open Knowledge Format (OKF) v0.3: the rules `docs/product/` follows on top of OKF itself. ADR 0003 (product documents form one OKF bundle) records the decision. Where feature documents live is in [feature-bundles.md](feature-bundles.md). Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

## The bundle

`docs/product/` is one OKF v0.3 bundle, and `docs/product/index.md` is its root. The root `index.md` is the only file in the bundle whose front matter describes the bundle:

```yaml
---
okf_version: "0.3"
title: Shared calendars product documents
description: Foundation documents, ideas, shaping and feature specs for a shared-calendar product.
---
```

`okf_version: "0.3"` is required, as a quoted string. `title`, `description`, `license` and `x-` keys are optional. The index generator keeps this front matter byte for byte and regenerates the body below it, so prose for readers goes in `README.md`, not in the root index.

ADRs, engineering references and test code stay outside `docs/product/`. Links to them are external links, which OKF consumers accept even when broken.

## Files in the bundle

| File | Role | Front matter |
|------|------|--------------|
| `index.md` | Generated directory listing, in every directory | Root only |
| `log.md` | Feature log in a feature bundle, lineage log in `features/`; reserved at every level | None |
| `README.md`, `AGENTS.md`, `CONTEXT.md` | Guidance for readers and agents, and the product glossary. Never concepts, whatever their front matter says | None; never a `type` |
| Any other `.md` file | A product document: an OKF concept | Required |
| An [archived original](#archived-originals) | The PRD or TRD written with 0.1.0, archived byte for byte by [modernization](modernization.md). Not a concept | None |
| `.feature` files and other non-Markdown files | Assets; a link or a delta may name them | None |
| Implementation code, such as `.ts`, `.js`, `.py`, `.rs`, `.go`, `.swift`, `.kt`, `.java` or `.sh` files | Not allowed. Code lives outside the bundle. It may link to its feature with an optional `@feature` tag or the path convention ([feature-tags.md](feature-tags.md)); an untagged codebase is supported | — |
| Names that start with `.` | Not part of the bundle | — |

A `log.md` is a flat list of entries grouped under `## YYYY-MM-DD` date headings, the form OKF v0.3 requires. Each entry is one list item; its details nest inside it. See [feature-bundles.md](feature-bundles.md#feature-log).

### Archived originals

The profile checks skip an archived original, and the index lists it under Other files. A file is one only when all of these hold:

- It is a `PRD.md` or `TRD.md` with no front matter.
- It sits directly in `features/{feature}/changes/archive/YYYY-MM-DD-initial/`.
- That archive has no `deltas/`.
- The feature's `log.md` has a Modernized entry that links the archive.

Any other file there, and a PRD in a canonized change's archive, is checked as usual.

### Symbolic links

- **A link that resolves outside `docs/product/`** is not part of the bundle: OKF consumers do not follow one out of the bundle. The index generator neither reads nor lists it, and the profile check reports it.
- **An `index.md`** is always a regular file. The generator writes nothing while any `index.md` is a symbolic link.
- **The bundle root** is never a symbolic link. The script refuses a bundle path that is one, or a relative bundle path with a symbolic link among its directories, and exits 2. It does not check the directories above an absolute bundle path.

## Front matter

Every product document opens with front matter:

```yaml
---
type: feature-spec-facet
title: Invitations
description: How people are invited to a shared calendar and how they respond.
status: stable
tags:
- workflow
---
```

- `type`: one value from the closed list below. Lowercase kebab-case.
- `title`: the document's name.
- `description`: one sentence about what the document covers. The index lists it beside the title.
- `status`: the OKF readiness the document's path gives it. See [Status](#status).
- `tags`: optional, a YAML list. What a facet spec covers, or `companion` on a vision companion.
- Keys of the skill's own use the `x-` prefix, such as `x-amends: {feature}` on a shaping document that amends an existing feature.

Quote a value that contains `: `, such as `title: "PRD: invite-expiry"`, or it does not parse as YAML.

Front matter is read as YAML 1.2 with the core schema, as OKF v0.3 requires. Only `true` and `false` (in any of their core-schema spellings) are booleans, and there are no dates: `title: On` and `title: 2026-12-01` are strings. A plain `2026`, `1.5` or `null` is still a number or a null, so quote a title that looks like one.

Spec units carry stable IDs in the body, such as `FR-12`, not in front matter, so a unit keeps its identity when files move. Typed relationships between documents wait for upstream OKF; until then documents link to each other with ordinary links.

## Types

The `type` list is closed. A document whose type is not on it fails the profile checks.

| Type | Document | Where it lives |
|------|----------|----------------|
| `constitution` | The product constitution | `constitution.md`; approved versions in `constitutions/` |
| `vision` | The product vision, and its companion documents | `vision.md`; approved versions in `visions/`; companions linked from the vision |
| `research-note` | Evidence, such as market context | `research/` |
| `idea` | An idea | `ideas/` |
| `shaping` | A shaping document | `shaping/{feature}--{change}/{change}.md` |
| `feature-spec-overview` | A feature overview | `features/{feature}/{feature}-spec.md` |
| `feature-spec-facet` | A facet spec | `features/{feature}/{facet}.md` |
| `prd` | A change's PRD | `PRD.md` in a change directory |
| `trd` | A change's TRD | `TRD.md` in a change directory |
| `delta` | A delta | `deltas/{facet}.delta.md` in a change directory |
| `story` | A user story | `stories/` in a change directory or at the feature root |
| `delivery-plan` | The delivery plan | `roadmap.md` |
| `open-questions` | The open-questions register | `open-questions.md` |

A vision companion uses type `vision` with the tag `companion`, so the closed list stays as it is. Any `vision` document other than `vision.md` and its approved versions in `visions/` must carry that tag.

## Tags

Tags are open: each product names its facets in its own words. A starter set for facet specs: `workflow`, `contract`, `policy`, `data`, `integration`, `permissions`, `entitlement`, `notification`, `screen`, `quality`, `user-type`.

## Status

OKF `status` mirrors the path; the path is the authority (ADR 0001, stage directories carry authority). For the stage directories, use the tables in [feature-bundles.md](feature-bundles.md#the-product-bundle) and [changes-and-deltas.md](changes-and-deltas.md#change-states). The rest of the bundle follows the same rule: archives are `deprecated`, everything current outside `ideas/` and `shaping/` is `stable`.

| Path | OKF `status` |
|------|--------------|
| `constitution.md`, `vision.md`, vision companions, `roadmap.md`, `open-questions.md`, `research/` | `stable` |
| `constitutions/`, `visions/` (approved versions kept as history) | `deprecated` |

The profile check applies the rule as: `draft` under `ideas/` and `shaping/`; `deprecated` under `features/{feature}/changes/archive/`, `constitutions/` and `visions/`; `stable` everywhere else. Moving a document between these paths changes its `status` in the same pull request.

The constitution's `Status: Approved` line is its own approval metadata, written in the body. It is separate from OKF `status`.

## Indexes

Every directory in the bundle has a generated `index.md`; an empty directory's index has one empty heading and lists nothing. Regenerate them from the project root with:

```bash
python3 "<skill-dir>/scripts/okf-profile.py" index docs/product
```

`<skill-dir>` is the directory that holds this skill's `SKILL.md`, wherever the plugin is installed. The script path resolves from there; the bundle path, `docs/product`, resolves from the project root. While feature folders written with 0.1.0 await modernization, add one `--pending` for each, so the generator writes no index into them ([Checks](#checks), [While modernization is in progress](open-questions.md#while-modernization-is-in-progress)).

Run it in every pull request that adds, moves, renames or removes a document, or changes a title or description, and commit the result. Don't edit an index by hand; the freshness check fails on any difference.

Each index has up to three sections:

- **Documents**: each concept, as its title linked to the file, then its description.
- **Directories**: each subdirectory, with a description from its lead document (the overview of a feature, the shaping document of a shaping directory, the PRD of a change) or, for the standard directories, a fixed one.
- **Other files**: `log.md`, `README.md`, `AGENTS.md`, `CONTEXT.md` and assets. A `.feature` file is described by its `Feature:` line.

The generator escapes Markdown punctuation in link labels, so a title such as `Handling ] in input`, `Q&amp;A` or `~~draft~~` reads as written, and percent-encodes file names in link destinations.

When the bundle has no root `index.md`, the generator writes one that declares `okf_version: "0.3"`; when it has one, regenerating keeps the root's front matter. When a directory empties, its index stays, with one empty `# Documents` heading, because OKF v0.3 gives every index body at least one headed section; remove the directory to remove its index.

## Checks

Two checks run on the bundle, and they stay separate.

**Profile checks** cover this skill's rules. Run `python3 "<skill-dir>/scripts/okf-profile.py" check docs/product` from the project root. They check that:

- the root declares `okf_version: "0.3"`;
- every Markdown file other than the reserved files, `README.md`, `AGENTS.md`, `CONTEXT.md` and archived originals has a `type`, and that it is on the closed list;
- `README.md`, `AGENTS.md` and `CONTEXT.md` carry no `type`;
- `title`, `description` and `status` are present;
- `status` matches the path;
- `tags` is a list, and a vision companion carries `companion`;
- no symbolic link resolves outside the bundle;
- no implementation code file sits in the bundle;
- every index is a fresh, regular file.

**OKF conformance** covers generic OKF v0.3. Run the upstream validator, [`skills/okf-generate/scripts/validate.py`](https://github.com/open-knowledge-format/open-knowledge-format/blob/527e81aff55992be21507e97004286789126f88c/skills/okf-generate/scripts/validate.py), pinned to commit `527e81aff55992be21507e97004286789126f88c`. It checks that front matter parses as YAML and that `index.md` and `log.md` follow their reserved formats. It needs PyYAML.

```bash
curl -fsSLo /tmp/okf-validate.py \
  https://raw.githubusercontent.com/open-knowledge-format/open-knowledge-format/527e81aff55992be21507e97004286789126f88c/skills/okf-generate/scripts/validate.py
python3 /tmp/okf-validate.py docs/product
```

The validator warns that `README.md`, `AGENTS.md` and `CONTEXT.md` are not concepts; that is expected. A bundle can pass the upstream validator and still fail the profile: a document with `type: roadmap` is conformant OKF but is not on the closed list. Run both in CI, and treat a profile failure or a validator error as a failed build.

### Checks during modernization

While a project is being modernized, the feature folders written with 0.1.0 that are not yet converted fail the profile checks. Give the script one `--pending` for each feature folder still in the 0.1.0 layout:

| Command | With `--pending` |
|---------|------------------|
| `check --pending {unconverted} docs/product` | Skips only those folders, naming each one it skips, and checks everything else in full: the root, the files directly in `features/`, the feature being converted and every feature converted earlier |
| `index --pending {unconverted} docs/product`, with or without `--check` | Skips the same folders, so regenerating the indexes writes nothing into a folder not yet converted. `features/index.md` still lists it. |

The script refuses a `--pending` that names a folder not in the 0.1.0 layout. `scripts/open-questions.py` takes the same `--pending`, and [open-questions.md](open-questions.md#while-modernization-is-in-progress) says which folders count as that layout.

The scoped commands are for the transition only: after the last conversion, the whole-bundle profile check and the validator run in CI ([modernization.md](modernization.md#finishing-the-modernization-pr)).

### Exit codes

The profile script and the validator exit 0 on success and 1 on a failure; the profile script exits 2 on a usage problem, such as a bundle path that is or passes through a symbolic link, or a `--pending` that names no feature folder in the 0.1.0 layout. Both need PyYAML. The profile script reads front matter as YAML 1.2 core, so a `null` value counts as missing and a quoted comma stays inside its tag.

## Consumers

- **Direct agent navigation.** An agent reads `docs/product/index.md`, follows the listings to the documents its task needs, and reads `type`, `description` and `status` before opening a file.
- **The upstream validator**, pinned as above. The skill's own fixture, `tests/fixtures/okf-profile/`, passes both the validator and the profile checks.
- This repository's `okf-bundle` skill targets OKF v0.2. It becomes a third consumer once #43 (okf-bundle v0.3 upgrade) lands.

## Rollback

To leave the profile, remove the front matter from the product documents and delete the generated `index.md` files. Directory layout and document content stay as they are. Moving a project from this skill's 0.1.0 layout into the bundle is modernization: see [modernization.md](modernization.md).
