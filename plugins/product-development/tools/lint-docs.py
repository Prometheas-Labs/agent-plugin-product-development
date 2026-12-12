#!/usr/bin/env python3
"""Check the format of the product-development docs, never their wording.

    lint-docs.py [REPO_ROOT]

Rules:
  - relative links and heading anchors resolve
  - SKILL.md reaches every file under references/ by links
  - SKILL.md has a name, a description and a router's size
  - each document template passes okf-profile.py's document check
  - every open-questions table has the columns open-questions.py reads
  - a command runs a shipped script by its installed path

Prints one `file:line: message` per finding and exits 1 when there is any.
It reads links, anchors and tables with open-questions.py's own functions and
front matter with okf-profile.py's, so it agrees with the scripts. Like
okf-profile.py, it needs PyYAML.
"""

import importlib.util
import re
import shutil
import sys
import tempfile
from pathlib import Path

PLUGIN = "plugins/product-development"
SKILL = f"{PLUGIN}/skills/product-development"
MAX_CHARS, MAX_LINES = 20_000, 120

CODE_SPAN = re.compile(r"(?<!`)(`+)(?!`)(.+?)(?<!`)\1(?!`)")
SCRIPT = r"(?:scripts/)?(?:(?:open-questions|okf-profile|feature-tags)\.py|init\.sh)\b"
# After `./`, only a script with an argument is a command; alone it names the file.
BARE_COMMAND = re.compile(rf'\b(?:python3|bash|sh) "?(?:\./)?{SCRIPT}|(?<![\w./])\./{SCRIPT}[ \t]+[^\s`]')

sys.dont_write_bytecode = True


def load_script(name):
    path = Path(__file__).resolve().parents[1] / "skills/product-development/scripts" / name
    spec = importlib.util.spec_from_file_location(path.stem.replace("-", "_"), path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


oq, okf = load_script("open-questions.py"), load_script("okf-profile.py")


def links(text):
    """Yield (line number, href) for each relative link outside code. An href
    such as <link>, with no path or anchor in the brackets, is a placeholder."""
    lines = [""] * len(text.splitlines())
    for number, line in oq.content_lines(text):
        lines[number - 1] = CODE_SPAN.sub(lambda m: "x" * len(m[0]), line)
    body, refs = "\n".join(lines), oq.references(text)
    for match in oq.REF_LINK.finditer(body):
        href = oq.link_href(match, refs) or ""
        if href.startswith("<"):
            href = href.strip("<>") if re.search(r"[./#]", href) else ""
        if href and not oq.EXTERNAL.match(href) and not href.startswith("/"):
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
        if not anchor or target.suffix != ".md" or not target.is_file():
            continue
        if anchor not in oq.anchors(target.read_text(encoding="utf-8", errors="replace")):
            findings.append((path, number, f"link {href}: no such heading or anchor"))
    return findings, linked


def check_template(path):
    """Run the profile check on a document template, at a path that gives its
    status: a delta is written in shaping/, the others are stable."""
    kind = path.name.removesuffix(".md.tmpl")
    with tempfile.TemporaryDirectory() as work:
        bundle = Path(work).resolve()
        document = bundle / ("shaping" if kind == "delta" else "") / f"{kind}.md"
        document.parent.mkdir(exist_ok=True)
        shutil.copyfile(path, document)
        problems = [problem.partition(": ")[2] for problem in okf.check_document(bundle, document)]
        if not problems and (okf.front_matter(document) or {}).get("type") != kind:
            problems = [f"type is not '{kind}'"]
    return [(path, 1, problem) for problem in problems]


def check_skill(path, text, linked):
    findings = []
    try:
        keys = okf.front_matter(path) or {}
    except okf.FrontMatterError as exc:
        findings.append((path, 1, str(exc)))
    else:
        if keys.get("name") != path.parent.name:
            findings.append((path, 1, f"front matter name is not {path.parent.name}"))
        if okf.blank(keys.get("description")) or not isinstance(keys["description"], str):
            findings.append((path, 1, "front matter description is missing or not a string"))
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
    pages = sorted(page for page in pages if page.is_file() and skill / "tests" not in page.parents)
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
            findings += check_template(path)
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
