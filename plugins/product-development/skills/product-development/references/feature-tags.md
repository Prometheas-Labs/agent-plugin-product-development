# Feature Tags

Load this reference when you write or review code for a ratified change, when a feature is renamed, split, merged or dropped, or when you set up the feature-tag check in a project. Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

The link from code to the feature it implements lives in the code. A feature tag names the feature in a documentation comment. Files that can't carry comments follow the feature path convention instead. A check fails whenever a tag or path names a feature that has no feature bundle, so the links can't go stale silently.

An agent changing a module reads its tags to find the feature spec that governs it, and canonization uses them to find the code that belongs to a change's feature.

## Tags in code

A tag is `@feature <feature-id>`, where `<feature-id>` is the name of a feature bundle directory, `docs/product/features/<feature-id>/`. Put it in the language's documentation comment, at file level or on the declaration it covers. A file can carry more than one tag, one feature ID per tag.

```ts
/**
 * Sends invitation reminders.
 * @feature workspace-invitations
 */
export function sendReminders() {}
```

```python
"""Calendar sharing.

@feature shared-calendars
"""
```

```rust
//! Calendar sync between invitations and calendars.
//! @feature workspace-invitations
//! @feature shared-calendars
```

```sh
#!/usr/bin/env bash
# Sends the weekly digest.
# @feature weekly-digest
```

The check recognizes these forms:

| Form | Files |
| --- | --- |
| `/** … */` block comments | JavaScript, TypeScript, Java, Kotlin, Swift, Scala, Groovy, C, C++, Objective-C, C#, Go, PHP, Dart, Rust |
| `///` and `//!` doc comments | Rust, Swift |
| Docstrings of modules, classes and functions | Python (`.py`, `.pyi`) |
| `#` comments, on their own line or after code outside quotes | Shell scripts (`.sh`, `.bash`, `.zsh`, `.ksh`, or any other file except Markdown with a `sh`, `bash`, `zsh`, `ksh` or `dash` shebang), YAML (`.yml`, `.yaml`) |

`@feature` anywhere else is not a tag, and the check ignores it: in a string literal, a YAML block scalar, a shell heredoc, an ordinary comment such as `//`, `/* */` or a Python `#` comment, or a file of any other kind, Markdown included. A tag written in one of these places is never checked, so it can go stale: use a recognized form. The scan is lexical, not a full parser for each language, so keep tags in plain doc comments.

## Known limits

The scan knows each language's common string forms: single- and double-quoted strings, backtick strings in JavaScript, TypeScript and Go, triple-quoted strings, Rust strings and raw strings across lines, shell and YAML quoted strings across lines, YAML block scalars and shell heredocs. Some rarer forms are read as code, so a doc-comment-shaped line inside one counts as a tag:

- C++ raw strings, `R"(…)"`;
- C# verbatim and raw strings, `@"…"` and `"""…"""`;
- PHP heredocs and nowdocs;
- a backtick inside a JavaScript or TypeScript regular-expression literal (for example `/`/`), which is read as opening a template string;
- a YAML trailing comment indented less than its block scalar's content but more than its header, which is read as scalar content.

A false tag that names a missing feature fails the check, which names its line. Move the text out of the literal, or exclude the directory if it is not source.

## Path convention

Assets, strict JSON and some configuration files can't hold comments. They map by path: a file under a `features/<feature-id>/` directory inside a scanned source root belongs to that feature, at any depth.

```text
src/assets/features/shared-calendars/palette.json      → shared-calendars
apps/web/features/workspace-invitations/icons/invite.svg → workspace-invitations
src/features/index.json                                 → unmapped: no feature directory
```

Every file under such a directory is checked, whatever its type. A path with more than one `features/<feature-id>/` segment names each of those features. Only the part of the path inside the source root counts: scanning `src/features/generated/assets` as a root maps nothing, because its `features/` directory sits above the root.

## Source roots and exclusions

The project names its source roots, such as `src`, `lib`, `apps` or `packages`. The check scans only those. It always skips:

- `docs/product/`, the product bundle, which holds documents rather than code, and the bundle `--product` names when it is another one;
- every directory whose name starts with a dot, such as `.git` or `.github`.

Pass any other directory to skip as an exclusion: test fixtures, generated or vendored code such as `node_modules`, and a framework's own `features` directory, such as Cucumber's, whose subdirectories are not feature IDs. Name such a directory exactly, so the exclusion doesn't hide path-mapped files elsewhere. An exclusion is a directory path relative to the project root. Shell wildcards match within one path segment, so `packages/*/test/fixtures` skips the fixtures of every package. The check warns about an exclusion that matched no directory, since that is usually a typo.

These rules apply to each source root and the directories above it, too. A root inside a skipped directory, such as `docs/product/features` or `src/.generated`, is skipped whole, and the check says so on stderr.

Tests need no tags: scenarios map them to features. A test directory can stay outside the source roots.

## Unmapped files

A file with no tag that sits outside any `features/<feature-id>/` directory is unmapped. That is allowed: the check never requires a file to be tagged.

Files whose location the tooling fixes, such as lockfiles, package manifests and framework-mandated entry points, stay unmapped. Don't move them under `features/` to map them.

An untagged codebase is a supported starting point. Tags are optional evidence when discovering a codebase's features in a [retrofit](retrofit.md), and tagging can follow once those features are ratified.

## What stays out of the feature bundle

The mapping lives in the code. Feature `index.md` files list documents and bundle assets but never implementation code, as the [OKF profile](okf-profile.md) requires. They never carry generated lists of code files, and nothing under `docs/product/` lists the code that implements a feature.

## The check

Run it from the project root, naming the source roots:

```bash
python3 "<skill-dir>/scripts/feature-tags.py" check src apps --exclude src/test/fixtures --exclude apps/web/test/fixtures
```

`<skill-dir>` is this skill's installed directory. `--product <bundle>` points the check at a product bundle other than `docs/product`; both are skipped.

It reports each tag or path whose feature has no directory under `docs/product/features/`, and each tag with no valid feature ID (lowercase kebab-case):

```text
src/reminders.ts:3: @feature workspace-invites: docs/product/features/workspace-invites/ does not exist
src/assets/features/weekly-digest/schedule.json: path names features/weekly-digest/, but docs/product/features/weekly-digest/ does not exist
2 feature-tag problems (14 tags and 6 paths checked)
```

Exit 0 means every tag and path names an existing feature. Exit 1 lists the problems, including a source file that could not be read and a Python file that could not be parsed. Binary files are skipped, not reported. Exit 2 is a usage problem, such as a source root that doesn't exist.

The check fails only when a referenced feature ID disappears: when a feature is renamed, merged into another or dropped, it fails until the code is updated. A split that keeps the old ID passes, so reviewers confirm that code moved to the new feature carries the new ID. Update the tags and paths in the same pull request that changes the feature bundle, so the check passes when it merges.

## Running the check in CI

Run the check on every pull request. The script needs Python 3.9 or later and nothing outside the standard library. Either copy it into the repository, or check out this plugin's repository at a pinned commit, as in this GitHub Actions workflow, `.github/workflows/feature-tags.yml`:

```yaml
name: Feature tags

on:
  pull_request:
  push:
    branches: [main]

permissions:
  contents: read

jobs:
  feature-tags:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v5
        with:
          persist-credentials: false
      - uses: actions/checkout@v5
        with:
          repository: Prometheas-Labs/agent-plugins
          ref: <full-commit-sha> # the skill version the project uses
          path: .product-development
          persist-credentials: false
      - name: Check feature tags
        env:
          SKILL_DIR: .product-development/plugins/product-development/skills/product-development
        run: |
          python3 "$SKILL_DIR/scripts/feature-tags.py" check src apps \
            --exclude src/test/fixtures --exclude apps/web/test/fixtures
```

Set `ref` to a full 40-character commit SHA of this repository, from a commit that contains `scripts/feature-tags.py`. A branch or tag can move, a short SHA is ambiguous, and an older commit lacks the script. The second checkout lands in a dot-directory, so a scan of `.` skips it. Replace the roots and exclusions with the project's own.

## Tagging new code

New code for a change links to the change's feature: by an `@feature` tag in a doc comment or, for a file that can't hold a comment, such as an image or strict JSON, by the path convention. Code that implements a feature-qualified delta, one that targets another feature ([changes-and-deltas.md](changes-and-deltas.md#deltas)), links to that feature instead. The handoff states this instruction ([implementation-handoff.md](implementation-handoff.md)).

The check validates only that each referenced feature ID exists. It can't tell whether new code is linked at all, or linked to the right feature. Reviewers verify the intended mapping against the handoff.
