#!/usr/bin/env python3
"""Parses front matter examples with the YAML loader of scripts/okf-profile.py.

    front_matter_examples.py SKILL_DIR

An example is a file in references/*.md or under templates/ that opens with
'---', or a fenced block in one, nested blocks included, that does. Prints
each one that does not parse or whose type the profile does not know, and the
number checked. Exits 1 when any fails, 2 on bad usage.
"""

from __future__ import annotations

import importlib.util
import re
import sys
from pathlib import Path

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


def examples(skill: Path):
    files = sorted((skill / "references").glob("*.md"))
    files += sorted(path for path in (skill / "templates").rglob("*") if path.is_file())
    for path in files:
        text = path.read_text(encoding="utf-8")
        name = str(path.relative_to(skill))
        if text.startswith("---\n"):
            yield name, text
        for line, block in fenced_blocks(text.splitlines(keepends=True)):
            if block.startswith("---\n"):
                yield f"{name}:{line}", block


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        sys.stderr.write(__doc__)
        return 2
    skill = Path(argv[1])
    profile = load_profile(skill)
    found = list(examples(skill))
    failed = 0
    for label, text in found:
        try:
            block, _ = profile.split_front_matter(text)
            if block is None:
                raise profile.FrontMatterError("no front matter")
            kind = profile.parse_front_matter(block).get("type")
            if kind is not None and kind not in profile.TYPES:
                raise profile.FrontMatterError(f"type {kind!r} is not in the closed type list")
        except profile.FrontMatterError as exc:
            failed += 1
            print(f"{label}: {exc}")
    print(f"{len(found)} front matter examples, {failed} invalid")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
