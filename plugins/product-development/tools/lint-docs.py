#!/usr/bin/env python3
"""Check the format of the product-development docs, never their wording.

    lint-docs.py [REPO_ROOT]

Rules:
  - relative links and heading anchors resolve
  - SKILL.md reaches every file under references/ by links
  - SKILL.md has a name, a description and a router's size
  - each document template opens with the front matter okf-profile.py checks
  - every open-questions table has the columns open-questions.py reads
  - a command runs a shipped script by its installed path

Prints one `file:line: message` per finding and exits 1 when there is any.
Links, anchors and tables are read with open-questions.py's own functions, so
the linter and the script agree on them. Python standard library only.
"""

import importlib.util
import re
import sys
from pathlib import Path

PLUGIN = "plugins/product-development"
SKILL = f"{PLUGIN}/skills/product-development"
MAX_CHARS, MAX_LINES = 20_000, 120

CODE_SPAN = re.compile(r"(?<!`)(`+)(?!`)(.+?)(?<!`)\1(?!`)")
BARE_COMMAND = re.compile(
    r"\b(?:python3|bash|sh) \"?(?:\./)?(?:scripts/)?(?:(?:open-questions|okf-profile|feature-tags)\.py|init\.sh)\b"
)

sys.dont_write_bytecode = True
_script = Path(__file__).resolve().parents[1] / "skills/product-development/scripts/open-questions.py"
_spec = importlib.util.spec_from_file_location("open_questions", _script)
oq = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(oq)


def links(text):
    """Yield (line number, href) for each relative link outside code. An href
    with a <placeholder> is an example, not a link."""
    lines = [""] * len(text.splitlines())
    for number, line in oq.content_lines(text):
        lines[number - 1] = CODE_SPAN.sub(lambda m: "x" * len(m[0]), line)
    body, refs = "\n".join(lines), oq.references(text)
    for match in oq.REF_LINK.finditer(body):
        href = oq.link_href(match, refs)
        if href and not oq.EXTERNAL.match(href) and not href.startswith(("/", "<")):
            yield body.count("\n", 0, match.start()) + 1, href


def check_links(path, text):
    """Return (findings, linked files)."""
    findings, linked = [], set()
    for number, href in links(text):
        name, _, anchor = href.partition("#")
        target = (path.parent / name).resolve() if name else path
        if not target.exists():
            findings.append((path, number, f"link {href}: no such file"))
            continue
        linked.add(target)
        if anchor and (target.is_dir() or anchor not in oq.anchors(target.read_text(encoding="utf-8"))):
            findings.append((path, number, f"link {href}: no such heading or anchor"))
    return findings, linked


def front_matter(text):
    """Return the top-level keys of a front matter block, or None without one."""
    lines = text.splitlines()
    if lines[:1] != ["---"] or "---" not in lines[1:]:
        return None
    pairs = (line.partition(":") for line in lines[1 : lines.index("---", 1)] if line[:1].isalpha())
    return {key: value.strip() for key, _, value in pairs}


def check_front_matter(path, text, required):
    """required maps each key to its value, or to None for any value."""
    keys = front_matter(text)
    if keys is None:
        return [(path, 1, "no front matter block")]
    findings = []
    for key, want in required.items():
        value = keys.get(key, "")
        if not value or (want and value != want):
            findings.append((path, 1, f"front matter needs {key}: {want or '<text>'}"))
        elif value[0] not in "\"'" and (": " in value or " #" in value):
            findings.append((path, 1, f"front matter {key} needs quotes: YAML reads ': ' and ' #' as syntax"))
    return findings


def check_skill(path, text, linked):
    findings = check_front_matter(path, text, {"name": path.parent.name, "description": None})
    if len(text) > MAX_CHARS:
        findings.append((path, 1, f"{len(text)} characters; at most {MAX_CHARS}"))
    if len(text.splitlines()) > MAX_LINES:
        findings.append((path, 1, f"{len(text.splitlines())} lines; at most {MAX_LINES}"))
    reached, queue = set(), [path]
    while queue:
        page = queue.pop()
        if page not in reached:
            reached.add(page)
            queue += linked.get(page, ())
    for ref in sorted((path.parent / "references").rglob("*.md")):
        if ref not in reached:
            findings.append((ref, 1, "no chain of links from SKILL.md reaches this file"))
    return findings


def check_lines(path, text):
    """Check tables and commands, code blocks included: people copy them."""
    findings = []
    for number, line in enumerate(text.splitlines(), 1):
        cells = oq.split_row(line) if line.lstrip().startswith("|") else []
        if [c.lower() for c in cells[:2]] == ["id", "question"] and cells != oq.COLUMNS:
            findings.append((path, number, f"open-questions columns must be: {' | '.join(oq.COLUMNS)}"))
        if BARE_COMMAND.search(line):
            findings.append((path, number, 'name the script by its installed path, "<skill-dir>/scripts/..."'))
    return findings


def lint(root):
    skill = root / SKILL
    pages = [*root.glob("*.md"), *(root / "docs").rglob("*.md"), *(root / PLUGIN).rglob("*.md")]
    pages = sorted(page for page in pages if skill / "tests" not in page.parents)
    templates = sorted((skill / "templates").rglob("*.tmpl"))
    findings, linked = [], {}
    for path in pages:
        found, linked[path] = check_links(path, path.read_text(encoding="utf-8"))
        findings += found
    for path in pages + templates:
        if skill in path.parents:
            findings += check_lines(path, path.read_text(encoding="utf-8"))
    for path in templates:
        kind = path.name.removesuffix(".md.tmpl")
        # AGENTS.md, README.md and the logs are not OKF concepts.
        if kind not in ("AGENTS", "README") and not kind.endswith("-log"):
            required = {"type": kind, "title": None, "description": None}
            required["status"] = "draft" if kind == "delta" else "stable"
            findings += check_front_matter(path, path.read_text(encoding="utf-8"), required)
    path = skill / "SKILL.md"
    return findings + check_skill(path, path.read_text(encoding="utf-8"), linked)


def main(argv):
    root = Path(argv[1] if len(argv) > 1 else Path(__file__).parents[3]).resolve()
    findings = lint(root)
    for path, number, message in findings:
        print(f"{path.relative_to(root)}:{number}: {message}")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
