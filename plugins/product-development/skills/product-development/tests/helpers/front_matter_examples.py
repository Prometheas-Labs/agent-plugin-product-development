#!/usr/bin/env python3
"""Parses front matter examples with the YAML loader of scripts/okf-profile.py.

    front_matter_examples.py SKILL_DIR

An example is a file in references/*.md or under templates/, or a fenced
block in one, nested blocks included, that holds front matter. Prints each one
that does not open with it, does not parse or has a type the profile does not
know, each EXPECTED type without an example, and the number checked. Exits 1
when any fails, 2 on bad usage.
"""

from __future__ import annotations

import importlib.util
import re
import sys
from pathlib import Path

# Types with no document template, so people copy the example.
EXPECTED = ("constitution", "research-note", "story")
# A lowercase key, so a thematic break before "Note: ..." is not front matter.
FRONT_MATTER = re.compile(r"^---\n(?:#.*\n)*[a-z][\w-]*:", re.MULTILINE)
FENCE = re.compile(r"^(\s*)(`{3,}|~{3,})")


def load_profile(skill: Path):
    sys.dont_write_bytecode = True  # leave no __pycache__ beside the script
    spec = importlib.util.spec_from_file_location("okf_profile", skill / "scripts" / "okf-profile.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def fenced_blocks(lines: list[str], offset: int = 0):
    """Yield (line number, text) for each fenced block in Markdown lines,
    and for each block nested inside one."""
    index = 0
    while index < len(lines):
        match = FENCE.match(lines[index])
        if not match:
            index += 1
            continue
        indent, fence = match.groups()
        closing = re.compile(rf"^\s*{re.escape(fence[0])}{{{len(fence)},}}\s*$")
        end = index + 1
        while end < len(lines) and not closing.match(lines[end]):
            end += 1
        inner = [line[len(indent) :] for line in lines[index + 1 : end]]
        yield offset + index + 1, "".join(inner)
        yield from fenced_blocks(inner, offset + index + 1)
        index = end + 1


def has_front_matter(text: str) -> bool:
    """Whether text holds front matter, wherever it starts, outside the
    blocks nested in it."""
    for _, block in fenced_blocks(text.splitlines(keepends=True)):
        text = text.replace(block, "", 1)
    return bool(FRONT_MATTER.search(text))


def examples(skill: Path):
    files = sorted((skill / "references").glob("*.md"))
    files += sorted(path for path in (skill / "templates").rglob("*") if path.is_file())
    for path in files:
        text = path.read_text(encoding="utf-8")
        name = str(path.relative_to(skill))
        if has_front_matter(text):
            yield name, text
        for line, block in fenced_blocks(text.splitlines(keepends=True)):
            if has_front_matter(block):
                yield f"{name}:{line}", block


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        sys.stderr.write(__doc__)
        return 2
    skill = Path(argv[1])
    profile = load_profile(skill)
    found = list(examples(skill))
    failed, kinds = 0, set()
    for label, text in found:
        try:
            block, _ = profile.split_front_matter(text)
            if block is None:
                raise profile.FrontMatterError("front matter does not come first")
            kind = profile.parse_front_matter(block).get("type")
            if kind is not None and kind not in profile.TYPES:
                raise profile.FrontMatterError(f"type {kind!r} is not in the closed type list")
            kinds.add(kind)
        except profile.FrontMatterError as exc:
            failed += 1
            print(f"{label}: {exc}")
    for kind in EXPECTED:
        if kind not in kinds:
            failed += 1
            print(f"no example has type {kind}")
    print(f"{len(found)} front matter examples, {failed} invalid")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
