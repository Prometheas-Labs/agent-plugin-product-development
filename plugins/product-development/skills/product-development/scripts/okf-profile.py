#!/usr/bin/env python3
"""Generate the indexes of docs/product/ and run the skill's OKF profile checks.

docs/product/ is one OKF v0.3 bundle. This script applies the skill's OKF
profile, references/okf-profile.md, to it. It checks the profile only;
generic OKF conformance is the upstream validator's job.

Usage:
    okf-profile.py index BUNDLE           write a fresh index.md in every directory
    okf-profile.py index --check BUNDLE   report missing or stale indexes; write nothing
    okf-profile.py check BUNDLE           run the profile checks, index freshness included
    okf-profile.py index [--check] --pending FEATURE... BUNDLE
    okf-profile.py check --pending FEATURE... BUNDLE
                                          skip features/FEATURE/, a feature folder
                                          still in the 0.1.0 layout; check and index
                                          everything else

BUNDLE is the bundle root, normally docs/product.

--pending is for modernization, which converts one feature folder written
with skill 0.1.0 at a time: until the last one is converted, the folders not
yet converted fail the checks, and index generation must not write into them.
Name each of them with its own --pending. Everything else is checked in full,
the features converted earlier included; features/index.md still lists every
feature directory. The script refuses, with exit status 2, a --pending that
names a folder not in the 0.1.0 layout: one with a feature spec overview
({feature}-spec.md) or a changes/ directory, with no PRD.md, or whose PRD.md
or TRD.md has front matter.

Archived originals are skipped: the PRD and TRD written with skill 0.1.0
that modernization archived byte for byte. Only a PRD.md or TRD.md with no
front matter, directly in features/{feature}/changes/archive/YYYY-MM-DD-initial/,
counts, and only when that archive holds no deltas/ and the feature's log.md
has a Modernized entry linking it. It is not a concept; the index lists it
under Other files.

Exit status:
    0  indexes are fresh, or every check passed
    1  a check failed, or a front matter block could not be read
    2  usage problem

The script needs Python 3.9 or later and PyYAML, which the upstream OKF
validator also needs. It reads front matter as YAML 1.2 with the core schema,
as OKF v0.3 section 4 requires, and applies the profile's rules to the typed
values: a null or empty value is missing, and a tag list is a YAML list of
strings. Keys the profile does not use are ignored.

BUNDLE must not be a symbolic link, and neither may any directory named in a
relative BUNDLE path: the script checks and writes the bundle where it is.
"""

from __future__ import annotations

import argparse
import os
import re
import sys
import urllib.parse
from pathlib import Path

try:
    import yaml
except ImportError:
    sys.stderr.write("okf-profile.py: needs PyYAML; install it for this Python, or use a shell that provides it\n")
    sys.exit(2)

OKF_VERSION = "0.3"

TYPES = (
    "constitution",
    "vision",
    "research-note",
    "idea",
    "shaping",
    "feature-spec-overview",
    "feature-spec-facet",
    "prd",
    "trd",
    "delta",
    "story",
    "delivery-plan",
    "open-questions",
)

# Guidance files keep their roles: they are never concepts, whatever their
# front matter says, and must not carry a type.
NOT_CONCEPTS = {"README.md", "AGENTS.md", "CONTEXT.md"}
RESERVED = {"index.md", "log.md"}

# Implementation code stays outside the bundle; it may link to features with
# optional @feature tags or the path convention (references/feature-tags.md). Scenarios (.feature) and
# document assets such as images, data and diagrams are allowed.
CODE_SUFFIXES = {
    ".js", ".jsx", ".mjs", ".cjs", ".ts", ".tsx", ".mts", ".cts", ".vue", ".svelte",
    ".py", ".pyi", ".pyw", ".rb", ".php", ".pl", ".pm", ".lua", ".r",
    ".java", ".kt", ".kts", ".scala", ".groovy", ".clj", ".ex", ".exs", ".erl",
    ".swift", ".m", ".mm", ".c", ".h", ".cc", ".cpp", ".cxx", ".hpp", ".hh",
    ".cs", ".fs", ".go", ".rs", ".dart", ".zig",
    ".sh", ".bash", ".zsh", ".ksh", ".fish", ".ps1", ".bat", ".cmd",
}
CODE_FILE = "implementation code; it lives outside docs/product/ (it may link to its feature with an optional @feature tag or the path convention)"

# Modernization archives a feature folder written with skill 0.1.0 as the
# feature's first change: the original PRD and TRD, byte for byte, with no
# front matter, in features/{feature}/changes/archive/YYYY-MM-DD-initial/.
# They are not concepts, so the profile checks skip them. The pair is
# identified explicitly, so a canonized change named `initial` or a stray
# file in the archive never passes as one: see is_archived_original().
ARCHIVED_ORIGINALS_DIR = re.compile(r"[0-9]{4}-[0-9]{2}-[0-9]{2}-initial")
ARCHIVED_ORIGINAL_NAMES = {"PRD.md", "TRD.md"}
ARCHIVED_ORIGINAL = "Archived original, kept byte for byte without front matter."
MODERNIZED_ENTRY = re.compile(r"^- \*\*Modernized:\*\*")

GENERATED_NOTE = (
    "<!-- Generated by the product-development skill: scripts/okf-profile.py index. "
    "Do not edit by hand; regenerate. -->"
)



class FrontMatterError(Exception):
    pass


class UnsafeIndex(Exception):
    """An index.md the generator must not write: it is a symbolic link."""


class CoreResolver(yaml.resolver.BaseResolver):
    """Plain-scalar resolution by the YAML 1.2 core schema (OKF v0.3 section
    4). PyYAML resolves by YAML 1.1, which reads On and no as booleans,
    2026-12-01 as a date and 1:30 as a sexagesimal number. Here only the
    core schema's nulls, booleans, integers and floats are typed; every other
    plain scalar is a string."""


for _tag, _pattern, _first in (
    ("tag:yaml.org,2002:null", r"~|null|Null|NULL|", ["~", "n", "N", ""]),
    ("tag:yaml.org,2002:bool", r"true|True|TRUE|false|False|FALSE", list("tTfF")),
    ("tag:yaml.org,2002:int", r"[-+]?[0-9]+|0o[0-7]+|0x[0-9a-fA-F]+", list("-+0123456789")),
    (
        "tag:yaml.org,2002:float",
        r"[-+]?(\.[0-9]+|[0-9]+(\.[0-9]*)?)([eE][-+]?[0-9]+)?|[-+]?\.(inf|Inf|INF)|\.(nan|NaN|NAN)",
        list("-+.0123456789"),
    ),
):
    CoreResolver.add_implicit_resolver(_tag, re.compile(rf"^(?:{_pattern})$"), _first)


class CoreConstructor(yaml.constructor.SafeConstructor):
    """Builds core-schema integers: 017 is decimal, 0o17 octal, 0x1F hex."""

    def construct_yaml_int(self, node):
        value = self.construct_scalar(node)
        if value.startswith("0o"):
            return int(value[2:], 8)
        if value.startswith("0x"):
            return int(value[2:], 16)
        return int(value, 10)


CoreConstructor.add_constructor("tag:yaml.org,2002:int", CoreConstructor.construct_yaml_int)


class UniqueKeyLoader(
    yaml.reader.Reader,
    yaml.scanner.Scanner,
    yaml.parser.Parser,
    yaml.composer.Composer,
    CoreConstructor,
    CoreResolver,
):
    """A safe YAML 1.2 core-schema loader that rejects a repeated mapping
    key, as OKF does."""

    def __init__(self, stream):
        yaml.reader.Reader.__init__(self, stream)
        yaml.scanner.Scanner.__init__(self)
        yaml.parser.Parser.__init__(self)
        yaml.composer.Composer.__init__(self)
        CoreConstructor.__init__(self)
        CoreResolver.__init__(self)


def construct_unique_mapping(loader, node, deep=False):
    loader.flatten_mapping(node)
    seen = set()
    for key_node, _ in node.value:
        key = loader.construct_object(key_node, deep=deep)
        try:
            repeated = key in seen
        except TypeError:
            continue
        if repeated:
            raise FrontMatterError(f"front matter repeats the key {key!r}")
        seen.add(key)
    return loader.construct_mapping(node, deep=deep)


UniqueKeyLoader.add_constructor(yaml.resolver.BaseResolver.DEFAULT_MAPPING_TAG, construct_unique_mapping)


# --- Front matter ---


def read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8").lstrip("﻿")


BOM = b"\xef\xbb\xbf"
UNCLOSED = "front matter opens with '---' but has no closing '---' line"


def split_front_matter(text: str) -> tuple[str | None, str]:
    """Return (block, body). block is None without front matter."""
    lines = text.splitlines(keepends=True)
    if not lines or lines[0].rstrip("\r\n") != "---":
        return None, text
    for index in range(1, len(lines)):
        if lines[index].rstrip("\r\n") == "---":
            return "".join(lines[1:index]), "".join(lines[index + 1 :])
    raise FrontMatterError(UNCLOSED)


def front_matter_bytes(data: bytes) -> bytes:
    """The front matter of a file exactly as written: a byte-order mark if
    there is one, both --- lines and their line endings. Empty without front
    matter."""
    bom = BOM if data.startswith(BOM) else b""
    lines = data[len(bom) :].splitlines(keepends=True)
    if not lines or lines[0].rstrip(b"\r\n") != b"---":
        return b""
    for index in range(1, len(lines)):
        if lines[index].rstrip(b"\r\n") == b"---":
            prefix = bom + b"".join(lines[: index + 1])
            return prefix if prefix.endswith((b"\n", b"\r")) else prefix + b"\n"
    raise FrontMatterError(UNCLOSED)


def parse_front_matter(block: str) -> dict:
    """Return the front matter block as a mapping of its YAML values."""
    try:
        values = yaml.load(block, Loader=UniqueKeyLoader)
    except yaml.YAMLError as exc:
        mark = getattr(exc, "problem_mark", None)
        where = f" at line {mark.line + 2}" if mark is not None else ""
        raise FrontMatterError(f"front matter is not valid YAML{where}") from None
    if values is None:
        return {}
    if not isinstance(values, dict):
        raise FrontMatterError("front matter is not a YAML mapping")
    return values


def front_matter(path: Path) -> dict | None:
    block, _ = split_front_matter(read_text(path))
    if block is None:
        return None
    return parse_front_matter(block)


# --- Bundle traversal ---


def visible(path: Path) -> bool:
    return not path.name.startswith(".")


def escapes(bundle: Path, path: Path) -> bool:
    """True when path resolves outside the bundle. OKF consumers do not
    follow a symbolic link out of the bundle (OKF v0.3 section 3.2), so the
    script never reads through one. bundle is already resolved."""
    try:
        path.resolve().relative_to(bundle)
    except (ValueError, OSError, RuntimeError):
        return True
    return False


def visible_children(directory: Path) -> list[Path]:
    return sorted((p for p in directory.iterdir() if visible(p)), key=lambda p: p.name)


def children(bundle: Path, directory: Path) -> list[Path]:
    """The visible entries of a directory that stay inside the bundle."""
    return [p for p in visible_children(directory) if not escapes(bundle, p)]


def directories(bundle: Path, directory: Path | None = None) -> list[Path]:
    """The bundle's visible directories, not following symbolic links."""
    directory = bundle if directory is None else directory
    found = [directory]
    for child in children(bundle, directory):
        if child.is_dir() and not child.is_symlink():
            found += directories(bundle, child)
    return found


def escaping_links(bundle: Path) -> list[str]:
    """Visible entries that are symbolic links resolving outside the bundle."""
    return [
        path.relative_to(bundle).as_posix()
        for directory in directories(bundle)
        for path in visible_children(directory)
        if escapes(bundle, path)
    ]


def modernized_archive(bundle: Path, feature: str, archive: str) -> bool:
    """True when the feature log has a Modernized entry that links
    changes/archive/{archive}/. An entry runs from its `- **Modernized:**`
    line to the next top-level list item or heading."""
    log = bundle / "features" / feature / "log.md"
    if log.is_symlink() or not log.is_file() or escapes(bundle, log):
        return False
    try:
        lines = read_text(log).splitlines()
    except (FrontMatterError, UnicodeDecodeError, OSError):
        return False
    link = re.compile(r"\]\(changes/archive/" + re.escape(archive) + r"/?\)")
    inside = False
    for line in lines:
        if MODERNIZED_ENTRY.match(line):
            inside = True
        elif line.startswith("- ") or line.startswith("#"):
            inside = False
        if inside and link.search(line):
            return True
    return False


def is_archived_original(bundle: Path, path: Path) -> bool:
    """True for an original PRD.md or TRD.md that modernization archived: no
    front matter block, directly in a
    features/{feature}/changes/archive/YYYY-MM-DD-initial/ directory that
    holds no deltas/, whose feature log has a Modernized entry linking it."""
    parts = path.relative_to(bundle).parts
    if not (
        len(parts) == 6
        and parts[0] == "features"
        and parts[2:4] == ("changes", "archive")
        and ARCHIVED_ORIGINALS_DIR.fullmatch(parts[4])
        and path.name in ARCHIVED_ORIGINAL_NAMES
    ):
        return False
    if os.path.lexists(path.parent / "deltas"):
        return False
    if not modernized_archive(bundle, parts[1], parts[4]):
        return False
    try:
        block, _ = split_front_matter(read_text(path))
    except (FrontMatterError, UnicodeDecodeError):
        return False
    return block is None


def is_concept(path: Path) -> bool:
    if path.suffix != ".md" or path.name in RESERVED or path.name in NOT_CONCEPTS:
        return False
    try:
        meta = front_matter(path)
    except (FrontMatterError, UnicodeDecodeError):
        return False
    return bool(meta) and isinstance(meta.get("type"), str) and bool(meta["type"].strip())


# --- Index generation ---

STANDARD_DIRECTORIES = {
    ("ideas",): "Early sketches with no requirements authority.",
    ("shaping",): "Changes being shaped: tentative designs, one directory per change.",
    ("features",): "Feature bundles: shipped behavior, ratified changes and their history.",
    ("research",): "Research notes: evidence and market context.",
    ("constitutions",): "Approved constitution versions, kept as history.",
    ("visions",): "Approved vision versions, kept as history.",
}

STANDARD_NAMES = {
    "changes": "Ratified changes waiting to ship or to be canonized.",
    "archive": "Canonized changes, kept as history.",
    "stories": "User stories.",
    "scenarios": "BDD scenarios.",
    "deltas": "Deltas: the spec units a change adds, modifies or removes.",
}


def one_line(text: str) -> str:
    return re.sub(r"\s+", " ", text).strip()


# Characters that would end a link label, start inline markup inside it
# (~~ strikethrough), or start a character reference (&amp;).
LABEL_SPECIAL = re.compile(r"([\\`*_\[\]<>&~])")


def label(text: str) -> str:
    """Escape text for a Markdown link label, so it reads as written."""
    return LABEL_SPECIAL.sub(r"\\\1", text)


def href(name: str) -> str:
    """Percent-encode a file name for a link destination; '/' stays."""
    return urllib.parse.quote(name)


def lead_document(bundle: Path, directory: Path) -> Path | None:
    """The concept that describes a directory: named for it, or its PRD."""
    name = directory.name
    candidates = [f"{name}.md", f"{name}-spec.md"]
    if "--" in name:
        candidates.append(name.split("--", 1)[1] + ".md")
    candidates.append("PRD.md")
    for candidate in candidates:
        path = directory / candidate
        if path.is_file() and not escapes(bundle, path) and is_concept(path):
            return path
    return None


def directory_description(bundle: Path, directory: Path) -> str:
    lead = lead_document(bundle, directory)
    if lead is not None:
        description = front_matter(lead).get("description")
        if isinstance(description, str) and description.strip():
            return one_line(description)
    parts = directory.relative_to(bundle).parts
    if parts in STANDARD_DIRECTORIES:
        return STANDARD_DIRECTORIES[parts]
    if directory.name == "archive" and directory.parent.name == "changes":
        return STANDARD_NAMES["archive"]
    if directory.name != "archive" and directory.name in STANDARD_NAMES:
        return STANDARD_NAMES[directory.name]
    return ""


def other_description(bundle: Path, path: Path) -> str:
    parts = path.relative_to(bundle).parts
    if path.name == "log.md":
        if parts == ("features", "log.md"):
            return "Lineage log: feature splits, merges and drops, dropped changes and closed promotion PRs."
        if len(parts) == 3 and parts[0] == "features":
            return "Feature log: dated history and the reasons behind each change."
        return "Dated history of this directory."
    if path.name == "README.md":
        return "Overview for readers."
    if path.name == "AGENTS.md":
        return "Guidance for agents working in this directory."
    if path.name == "CONTEXT.md":
        return "Glossary."
    if is_archived_original(bundle, path):
        return ARCHIVED_ORIGINAL
    if path.suffix == ".feature":
        try:
            for line in read_text(path).splitlines():
                if line.strip().startswith("Feature:"):
                    return one_line(line)
        except UnicodeDecodeError:
            return ""
    return ""


def entry(text: str, target: str, description: str) -> str:
    line = f"* [{label(text)}]({href(target)})"
    return f"{line} - {description}" if description else line


def index_body(bundle: Path, directory: Path) -> str:
    documents, subdirectories, others = [], [], []
    for child in children(bundle, directory):
        if child.is_dir():
            if not child.is_symlink():
                subdirectories.append(
                    entry(f"{child.name}/", f"{child.name}/", directory_description(bundle, child))
                )
        elif child.name == "index.md":
            continue
        elif is_concept(child):
            meta = front_matter(child)
            title = meta.get("title") if isinstance(meta.get("title"), str) else ""
            description = meta.get("description") if isinstance(meta.get("description"), str) else ""
            documents.append(entry(one_line(title) or child.name, child.name, one_line(description)))
        else:
            others.append(entry(child.name, child.name, other_description(bundle, child)))

    sections = [GENERATED_NOTE]
    for heading, lines in (("Documents", documents), ("Directories", subdirectories), ("Other files", others)):
        if lines:
            sections.append(f"# {heading}\n\n" + "\n".join(lines))
    if len(sections) == 1:
        # OKF v0.3 section 8: an index body has one or more headed sections,
        # so an empty directory's listing keeps one, with nothing under it.
        sections.append("# Documents")
    return "\n\n".join(sections) + "\n"


def root_prefix(bundle: Path) -> bytes:
    """The root index's front matter as bytes, kept exactly as written."""
    index = bundle / "index.md"
    if index.is_file() and not index.is_symlink():
        prefix = front_matter_bytes(index.read_bytes())
        if prefix:
            return prefix
    return f'---\nokf_version: "{OKF_VERSION}"\n---\n'.encode("utf-8")


def scoped_directories(bundle: Path, pending: frozenset[str]) -> list[Path]:
    """The bundle's directories, without the pending feature folders."""
    return [
        directory
        for directory in directories(bundle)
        if not in_pending(directory.relative_to(bundle).as_posix() + "/", pending)
    ]


def plan(bundle: Path, pending: frozenset[str] = frozenset()) -> dict[Path, bytes]:
    """Map each directory's index.md to its expected bytes. Every visible
    directory has one, except in a pending feature folder; an empty
    directory's index lists nothing."""
    expected: dict[Path, bytes] = {}
    for directory in scoped_directories(bundle, pending):
        index = directory / "index.md"
        body = index_body(bundle, directory).encode("utf-8")
        expected[index] = root_prefix(bundle) + b"\n" + body if directory == bundle else body
    return expected


SYMLINKED_INDEX = "a symbolic link; an index.md must be a regular file, which the generator never writes through"


def symlinked_indexes(bundle: Path, pending: frozenset[str] = frozenset()) -> list[str]:
    return [
        (directory / "index.md").relative_to(bundle).as_posix()
        for directory in scoped_directories(bundle, pending)
        if (directory / "index.md").is_symlink()
    ]


def stale_indexes(bundle: Path, pending: frozenset[str] = frozenset()) -> list[str]:
    problems = [f"{rel}: {SYMLINKED_INDEX}" for rel in symlinked_indexes(bundle, pending)]
    for index, content in plan(bundle, pending).items():
        rel = index.relative_to(bundle).as_posix()
        if index.is_symlink():
            continue
        if not index.is_file():
            problems.append(f"{rel}: missing; run okf-profile.py index")
        elif index.read_bytes() != content:
            problems.append(f"{rel}: stale; run okf-profile.py index")
    return problems


def write_file(path: Path, content: bytes) -> None:
    """Write content to path, refusing to follow a symbolic link there."""
    flags = os.O_WRONLY | os.O_CREAT | os.O_TRUNC | getattr(os, "O_NOFOLLOW", 0)
    descriptor = os.open(path, flags, 0o644)
    with os.fdopen(descriptor, "wb") as handle:
        handle.write(content)


def write_indexes(bundle: Path, pending: frozenset[str] = frozenset()) -> list[str]:
    """Write every stale or missing index outside the pending feature
    folders. Writes nothing while any of those index.md files is a symbolic
    link."""
    unsafe = symlinked_indexes(bundle, pending)
    if unsafe:
        raise UnsafeIndex("\n".join(f"{rel}: {SYMLINKED_INDEX}" for rel in unsafe))
    changed = []
    for index, content in plan(bundle, pending).items():
        rel = index.relative_to(bundle).as_posix()
        if not index.is_file() or index.read_bytes() != content:
            write_file(index, content)
            changed.append(f"wrote {rel}")
    return changed


# --- Profile checks ---


def expected_status(parts: tuple[str, ...]) -> str:
    """The OKF status a document's path gives it."""
    top = parts[0]
    if top in ("ideas", "shaping"):
        return "draft"
    if top == "features" and len(parts) > 4 and parts[2] == "changes" and parts[3] == "archive":
        return "deprecated"
    if top in ("constitutions", "visions") and len(parts) > 1:
        return "deprecated"
    return "stable"


def check_root(bundle: Path) -> list[str]:
    index = bundle / "index.md"
    want = f'index.md: the bundle root declares okf_version: "{OKF_VERSION}"'
    if index.is_symlink():
        return []  # The freshness check reports it; never read through it.
    if not index.is_file():
        return [f"{want}; there is no index.md"]
    try:
        block, _ = split_front_matter(read_text(index))
        if block is None:
            return [f"{want}; index.md has no front matter"]
        values = parse_front_matter(block)
    except FrontMatterError as exc:
        return [f"index.md: {exc}"]
    found = values.get("okf_version")
    if not isinstance(found, str) or found != OKF_VERSION:
        return [f"{want} as a quoted string; found {'nothing' if found is None else repr(found)}"]
    return []


def blank(value) -> bool:
    """A null or empty YAML value: OKF treats it as missing."""
    return value is None or (isinstance(value, str) and not value.strip())


def check_document(bundle: Path, path: Path) -> list[str]:
    rel = path.relative_to(bundle).as_posix()
    parts = path.relative_to(bundle).parts
    try:
        block, _ = split_front_matter(read_text(path))
        values = parse_front_matter(block) if block is not None else None
    except FrontMatterError as exc:
        return [f"{rel}: {exc}"]
    except UnicodeDecodeError:
        return [f"{rel}: not UTF-8 text"]

    if path.name in NOT_CONCEPTS:
        if values and "type" in values:
            return [f"{rel}: not a concept; remove its type (README.md, AGENTS.md and CONTEXT.md keep their roles)"]
        return []
    concept_type = values.get("type") if values else None
    if blank(concept_type):
        return [
            f"{rel}: no type; every product document has front matter with a type from the closed list "
            "(README.md, AGENTS.md and CONTEXT.md excepted)"
        ]

    problems = []
    if not isinstance(concept_type, str):
        problems.append(f"{rel}: type is not a string")
    elif concept_type not in TYPES:
        problems.append(f"{rel}: type '{concept_type}' is not in the closed type list")
    for key in ("title", "description"):
        value = values.get(key)
        if blank(value):
            problems.append(f"{rel}: {key} is missing")
        elif not isinstance(value, str):
            problems.append(f"{rel}: {key} is not a string")
    status = values.get("status")
    want = expected_status(parts)
    if blank(status):
        problems.append(f"{rel}: status is missing; the path gives '{want}'")
    elif not isinstance(status, str):
        problems.append(f"{rel}: status is not a string; the path gives '{want}'")
    elif status != want:
        problems.append(f"{rel}: status '{status}' does not match the path, which gives '{want}'")
    tags = values.get("tags")
    if tags is not None and not isinstance(tags, list):
        problems.append(f"{rel}: tags is a YAML list")
    elif tags is not None and not all(isinstance(tag, str) for tag in tags):
        problems.append(f"{rel}: tags is a YAML list of strings")
    tag_list = tags if isinstance(tags, list) else []
    is_foundation_vision = parts == ("vision.md",) or (parts[0] == "visions" and len(parts) > 1)
    if concept_type == "vision" and not is_foundation_vision and "companion" not in tag_list:
        problems.append(f"{rel}: a vision companion carries the tag 'companion'")
    return problems


ESCAPING_LINK = "a symbolic link that resolves outside the bundle; OKF consumers do not follow it"


def in_pending(rel: str, pending: frozenset[str]) -> bool:
    """True for a bundle-relative path inside a feature folder named with
    --pending: features/{feature}/... for a feature still in the 0.1.0 layout."""
    parts = rel.split("/")
    return len(parts) >= 3 and parts[0] == "features" and parts[1] in pending


def pending_problem(bundle: Path, name: str) -> str | None:
    """Why features/{name}/ can't be named with --pending, or None. Only a
    feature folder still in the 0.1.0 layout qualifies: a PRD.md and any
    TRD.md with no front matter, no feature spec overview and no changes/."""
    folder = bundle / "features" / name
    where = f"features/{name}"
    if "/" in name or name in {"", ".", ".."} or folder.is_symlink() or not folder.is_dir():
        return f"{where} is not a feature directory in {bundle}"
    if os.path.lexists(folder / f"{name}-spec.md"):
        return f"{where} is already converted: it has {where}/{name}-spec.md"
    if os.path.lexists(folder / "changes"):
        return f"{where} is already converted: it has {where}/changes/"
    prd = folder / "PRD.md"
    if prd.is_symlink() or not prd.is_file():
        return f"{where} has no PRD.md, so it is not a feature folder in the 0.1.0 layout"
    for doc in (prd, folder / "TRD.md"):
        if doc.is_symlink() or not doc.is_file():
            continue
        try:
            lines = read_text(doc).splitlines()
        except (UnicodeDecodeError, OSError):
            continue
        if lines and lines[0] == "---":
            return f"{where}/{doc.name} has front matter, so the folder is not in the 0.1.0 layout"
    return None


def check(bundle: Path, pending: frozenset[str] = frozenset()) -> tuple[list[str], int]:
    """Run the profile checks, skipping only the pending feature folders;
    everything else is checked as usual."""
    problems = check_root(bundle)
    problems += [f"{rel}: {ESCAPING_LINK}" for rel in escaping_links(bundle) if not in_pending(rel, pending)]
    documents = 0
    for directory in scoped_directories(bundle, pending):
        for path in children(bundle, directory):
            if path.is_file() and path.suffix == ".md" and path.name not in RESERVED:
                if is_archived_original(bundle, path):
                    continue
                documents += 1
                problems += check_document(bundle, path)
            elif path.is_file() and path.suffix.lower() in CODE_SUFFIXES:
                problems.append(f"{path.relative_to(bundle).as_posix()}: {CODE_FILE}")
    try:
        problems += stale_indexes(bundle, pending)
    except FrontMatterError as exc:
        problems.append(f"index.md: {exc}")
    return problems, documents


# --- Command line ---


def symlinked_path(bundle: Path) -> Path | None:
    """The first symbolic link in the bundle path as given, or None. The
    bundle itself is checked, and for a relative path every directory on
    the way to it, which sits inside the project the script runs from. The
    ancestors of an absolute path are outside what the caller names and are
    left alone."""
    steps = [bundle]
    if not bundle.is_absolute():
        steps = [Path(*bundle.parts[: n + 1]) for n in range(len(bundle.parts))]
    for step in steps:
        if step.is_symlink():
            return step
    return None


class Parser(argparse.ArgumentParser):
    def error(self, message):
        self.print_usage(sys.stderr)
        print(f"okf-profile.py: {message}", file=sys.stderr)
        sys.exit(2)


def main(argv: list[str] | None = None) -> int:
    parser = Parser(description="Generate docs/product/ indexes and run the OKF profile checks.")
    commands = parser.add_subparsers(dest="command", required=True, parser_class=Parser)
    index_cmd = commands.add_parser("index", help="write a fresh index.md in every directory")
    index_cmd.add_argument("--check", action="store_true", help="report missing or stale indexes; write nothing")
    check_cmd = commands.add_parser("check", help="run the profile checks, index freshness included")
    for cmd in (index_cmd, check_cmd):
        cmd.add_argument(
            "--pending",
            action="append",
            default=[],
            metavar="FEATURE",
            help="skip features/FEATURE/, a feature folder still in the 0.1.0 layout that awaits modernization; repeatable",
        )
        cmd.add_argument("bundle", type=Path)
    args = parser.parse_args(argv)

    bundle = args.bundle
    link = symlinked_path(bundle)
    if link is not None:
        print(
            f"okf-profile.py: {link}: a symbolic link; pass the bundle's real path, "
            "the script never checks or writes through a link",
            file=sys.stderr,
        )
        return 2
    if not bundle.is_dir():
        print(f"okf-profile.py: {bundle} is not a directory", file=sys.stderr)
        return 2
    bundle = bundle.resolve()

    pending = frozenset(args.pending)
    for name in sorted(pending):
        problem = pending_problem(bundle, name)
        if problem:
            print(
                f"okf-profile.py: --pending {name}: {problem}; name only feature folders still in the 0.1.0 layout",
                file=sys.stderr,
            )
            return 2
    skipped = [f"features/{name}/" for name in sorted(pending)]

    if args.command == "index":
        try:
            if args.check:
                problems = stale_indexes(bundle, pending)
                for problem in problems:
                    print(problem)
                return 1 if problems else 0
            for line in write_indexes(bundle, pending):
                print(line)
            for rel in skipped:
                print(f"skipped, pending modernization: {rel}")
            for rel in escaping_links(bundle):
                if not in_pending(rel, pending):
                    print(f"skipped {rel}: {ESCAPING_LINK}", file=sys.stderr)
        except UnsafeIndex as exc:
            print(exc, file=sys.stderr)
            print("okf-profile.py: wrote nothing; replace each symbolic link with a regular file", file=sys.stderr)
            return 1
        except FrontMatterError as exc:
            print(f"index.md: {exc}", file=sys.stderr)
            return 1
        return 0

    problems, documents = check(bundle, pending)
    for rel in skipped:
        print(f"skipped, pending modernization: {rel}")
    for problem in problems:
        print(problem)
    if problems:
        print(f"{len(problems)} profile problems in {bundle}")
        return 1
    print(f"profile checks passed: {documents} documents in {bundle}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
