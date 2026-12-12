#!/usr/bin/env python3
"""Open questions in a product OKF bundle: the generated index and the check points.

Usage:
  open-questions.py index    [--pending FEATURE]... <docs/product>
  open-questions.py check    [--pending FEATURE]... <docs/product>
  open-questions.py blocking [--pending FEATURE]... <docs/product> <target> --level design|implementation|release

index     Rewrites the generated index in <docs/product>/open-questions.md.
          Exits 1 if a link it would copy into the index does not resolve
          from the register: its file, and the heading or HTML anchor it names.
check     Exits 1 if the index is stale or any table or question link is
          invalid. Writes nothing.
blocking  Lists the open questions that hold <target> at a check point: those
          that name it at the checked level or an earlier one, or as
          `none yet`. A change also carries the questions scoped to its
          own documents, and a document step such as a delivery-plan step
          carries the questions that block its whole document. Approved
          deferrals don't hold it. Exits 1 if any do.
          <target> is a change as `{feature}/{change}`, or a document path
          relative to <docs/product>, with an optional `#anchor`, such as
          the delivery-plan step `roadmap.md#broader-rollout`. Exits 1 if
          a document target does not resolve: its file, and the heading
          or HTML anchor it names.

Every command first validates each open-questions table and every link to a
question anchor (`#oq-N`), and exits 1 on any problem. Each Blocks target
that names a document, by a path ending in `.md` or by a path and anchor,
must resolve to its file and to the heading or HTML anchor it names, so a
renamed heading or a moved document fails the check instead of silently
clearing the block. A table is an
open-questions table when it sits under an Open Questions heading, starts with
ID and Question columns, or has a row with a question ID; its header must then
match the columns exactly. Tables are read with or without outer pipes,
as GitHub renders them, and end where GitHub ends them: at a blank line or a
blockquote, heading, list item or code fence. Links may be inline, with or without a title, or
reference-style. The table
format is in the skill's references/open-questions.md. Archived changes
(`features/{feature}/changes/archive/`) are history: their tables are neither
indexed nor validated, but links to question anchors must resolve in every
document, the archive included, with one exception: the archived originals,
the PRD and TRD written with skill 0.1.0 that modernization keeps byte for
byte. Their own links are not followed, so history never blocks a live check;
links into them are checked like any other. They are identified as
okf-profile.py identifies them: a PRD.md or TRD.md with no front matter,
directly in features/{feature}/changes/archive/YYYY-MM-DD-initial/, when that
archive holds no deltas/ and the feature's log.md has a Modernized entry
linking it. Foundation snapshots (`visions/`, `constitutions/`) are history
too, and no command reads them: neither their tables nor their links are
followed or validated, so a stale snapshot never fails a check.

--pending is for modernization, which converts one feature folder written
with skill 0.1.0 at a time, and names the same folders as okf-profile.py's
--pending: each feature folder still in the 0.1.0 layout. Repeat it for each
one. Everything else is validated in full, the features converted earlier
included. Tables in a pending folder are not validated, since it holds 0.1.0
tables: a valid row there still counts, indexed and seen by blocking, and a
row in a table still in the 0.1.0 format is skipped. Question links are checked
everywhere except between pending folders: a link from a pending folder to a
document outside them is checked. A command refuses, with exit status 2, a
--pending that names a folder not in the 0.1.0 layout: one with a feature
spec overview ({feature}-spec.md) or a changes/ directory, with no PRD.md,
or whose PRD.md or TRD.md has front matter.
"""

import argparse
import datetime
import os
import re
import sys
from pathlib import Path, PurePosixPath

COLUMNS = ["ID", "Question", "Blocking level", "Blocks", "Resolution", "Deferred to", "Approval"]
LEVELS = ["design", "implementation", "release", "none yet"]
RESOLUTIONS = ["research", "spike", "maintainer decision", "measurement after shipping"]
RESERVED = {"index.md", "log.md", "README.md", "AGENTS.md"}
REGISTER = "open-questions.md"
# Approved copies of the foundation documents, kept as history.
SNAPSHOT_DIRS = {"visions", "constitutions"}
# The originals that modernization archives byte for byte, as
# okf-profile.py identifies them: see is_archived_original().
ARCHIVED_ORIGINALS_DIR = re.compile(r"[0-9]{4}-[0-9]{2}-[0-9]{2}-initial")
ARCHIVED_ORIGINAL_NAMES = {"PRD.md", "TRD.md"}
MODERNIZED_ENTRY = re.compile(r"^- \*\*Modernized:\*\*")
BEGIN = "<!-- open-questions index: begin (generated by scripts/open-questions.py; do not edit) -->"
END = "<!-- open-questions index: end -->"
BEGIN_PREFIX = "<!-- open-questions index: begin"
EMPTY = {"", "—", "–", "-"}

ID_CELL = re.compile(r'^<a name="(oq-\d+)"></a>(OQ-(\d+))$')
APPROVAL = re.compile(r"^(\d{4}-\d{2}-\d{2}), (.+)$")
APPROVAL_WHERE = re.compile(r"https?://\S|#\d+")
QUESTION_FRAGMENT = re.compile(r"^oq-\d+$")
EXTERNAL = re.compile(r"^[a-z][a-z0-9+.-]*:", re.IGNORECASE)
INLINE = r"""\(([^)\s]+)(?:\s+("[^"]*"|'[^']*'))?\s*\)"""
LINK = re.compile(r"\[([^\]]*)\]" + INLINE)
REF_LINK = re.compile(r"\[([^\]]*)\](?:" + INLINE + r"|\[([^\]]*)\])")
REF_DEF = re.compile(r"^ {0,3}\[([^\]]+)\]:\s*<?([^\s>]+)>?")
FENCE = re.compile(r"^ {0,3}(`{3,}|~{3,})")
HEADING = re.compile(r"^ {0,3}#{1,6}\s+(.*?)[\s#]*$")
# A line that starts another block and so ends a table: a blockquote,
# heading, list item or code fence.
BLOCK_START = re.compile(r"^ {0,3}(>|#{1,6}(\s|$)|[-+*]\s|\d{1,9}[.)]\s|`{3,}|~{3,})")
HTML_ANCHOR = re.compile(r"""<a\s+(?:name|id)=["']([^"']+)["']""")
QUESTION_ID = re.compile(r"\boq-\d+", re.IGNORECASE)


class Question:
    def __init__(self, path, line, qid, anchor, text, level, targets, resolution, deferred, approval,
                 deferred_ref, text_links, index_text):
        self.path = path
        self.line = line
        self.qid = qid
        self.anchor = anchor
        self.text = text
        self.level = level
        self.targets = targets
        self.resolution = resolution
        self.deferred = deferred
        self.approval = approval
        self.deferred_ref = deferred_ref
        self.text_links = text_links
        self.index_text = index_text

    @property
    def ref(self):
        return f"{self.path}#{self.anchor}"

    @property
    def number(self):
        return int(self.qid.split("-")[1])


def split_row(line):
    body = line.strip()
    if body.startswith("|"):
        body = body[1:]
    if body.endswith("|") and not body.endswith("\\|"):
        body = body[:-1]
    return [cell.strip() for cell in re.split(r"(?<!\\)\|", body)]


def is_delimiter(line):
    cells = split_row(line)
    return bool(cells) and all(re.fullmatch(r":?-{1,}:?", c) for c in cells)


def has_pipe(line):
    return re.search(r"(?<!\\)\|", line) is not None


def own_change(rel):
    """The `{feature}/{change}` a document belongs to, or None."""
    parts = PurePosixPath(rel).parts
    if len(parts) >= 3 and parts[0] == "shaping" and "--" in parts[1]:
        feature, change = parts[1].split("--", 1)
        return f"{feature}/{change}"
    if len(parts) >= 5 and parts[0] == "features" and parts[2] == "changes" and parts[3] != "archive":
        return f"{parts[1]}/{parts[3]}"
    return None


def is_plan_step(target):
    """A delivery-plan step: a path and anchor outside any change's documents."""
    path, _, fragment = target.partition("#")
    return bool(path and fragment) and own_change(path) is None


def is_archived(rel):
    parts = PurePosixPath(rel).parts
    return len(parts) >= 4 and parts[0] == "features" and parts[2] == "changes" and parts[3] == "archive"


def is_snapshot(rel):
    """An approved copy of a foundation document, such as visions/vision-v1.0.0.md."""
    parts = PurePosixPath(rel).parts
    return len(parts) >= 2 and parts[0] in SNAPSHOT_DIRS


def modernized_archive(bundle, feature, archive):
    """Whether the feature log has a Modernized entry that links
    changes/archive/{archive}/. An entry runs from its `- **Modernized:**`
    line to the next top-level list item or heading."""
    log = bundle / "features" / feature / "log.md"
    if log.is_symlink() or not log.is_file():
        return False
    try:
        lines = log.read_text(encoding="utf-8").splitlines()
    except (UnicodeDecodeError, OSError):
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


def is_archived_original(bundle, rel):
    """Whether a document is an original PRD.md or TRD.md that modernization
    archived: no front matter, directly in a
    features/{feature}/changes/archive/YYYY-MM-DD-initial/ directory that
    holds no deltas/, whose feature log has a Modernized entry linking it."""
    parts = PurePosixPath(rel).parts
    if not (
        len(parts) == 6
        and parts[0] == "features"
        and parts[2:4] == ("changes", "archive")
        and ARCHIVED_ORIGINALS_DIR.fullmatch(parts[4])
        and parts[5] in ARCHIVED_ORIGINAL_NAMES
    ):
        return False
    path = bundle / rel
    if os.path.lexists(path.parent / "deltas") or not modernized_archive(bundle, parts[1], parts[4]):
        return False
    try:
        lines = path.read_text(encoding="utf-8").lstrip("\ufeff").splitlines()
    except (UnicodeDecodeError, OSError):
        return False
    return not lines or lines[0] != "---"


def in_pending(rel, pending):
    """Whether a bundle-relative path is inside a feature folder named with
    --pending: features/{feature}/... for a feature still in the 0.1.0 layout."""
    parts = PurePosixPath(rel.partition("#")[0]).parts
    return len(parts) >= 3 and parts[0] == "features" and parts[1] in pending


def has_front_matter(path):
    try:
        lines = path.read_text(encoding="utf-8").lstrip("\ufeff").splitlines()
    except (UnicodeDecodeError, OSError):
        return False
    return bool(lines) and lines[0] == "---"


def pending_problem(bundle, name):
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
        if not doc.is_symlink() and doc.is_file() and has_front_matter(doc):
            return f"{where}/{doc.name} has front matter, so the folder is not in the 0.1.0 layout"
    return None


def bundle_relative(rel, href):
    """Resolves a link href found in document `rel` to a bundle-relative path."""
    path, _, fragment = href.partition("#")
    if path:
        joined = os.path.normpath(os.path.join(os.path.dirname(rel), path)).replace(os.sep, "/")
    else:
        joined = rel
    return f"{joined}#{fragment}" if fragment else joined


def rebase(rel, href):
    """Rewrites a relative href found in document `rel` to be bundle-relative,
    which is relative to the register at the bundle root."""
    if EXTERNAL.match(href) or href.startswith("/"):
        return href
    return bundle_relative(rel, href)


def references(text):
    """Reference-style link definitions in a document, by lowercased label."""
    refs = {}
    for _, line in content_lines(text):
        match = REF_DEF.match(line)
        if match:
            refs.setdefault(match.group(1).strip().lower(), match.group(2))
    return refs


def link_href(match, refs):
    """The href of an inline link, or of a reference-style link whose label
    is defined; None otherwise."""
    label, inline, _title, ref = match.groups()
    if inline is not None:
        return inline
    return refs.get((ref or label).strip().lower())


def single_link(cell, refs):
    """The href of a cell that is exactly one link, or None."""
    match = REF_LINK.fullmatch(cell)
    return link_href(match, refs) if match else None


def text_hrefs(text, refs):
    return [href for href in (link_href(m, refs) for m in REF_LINK.finditer(text)) if href]


def rebase_text(rel, text, refs):
    """Question text with its links made inline and rewritten for the register."""
    def inline(match):
        href = link_href(match, refs)
        if href is None:
            return match.group(0)
        title = f" {match.group(3)}" if match.group(3) else ""
        return f"[{match.group(1)}]({rebase(rel, href)}{title})"
    return REF_LINK.sub(inline, text)


def slug(heading):
    """A heading's anchor as GitHub generates it: from the rendered text, so
    link targets, HTML tags and emphasis markers drop out, while underscores
    inside words stay. A code span keeps its text as written."""

    # Set each code span aside behind a placeholder, so the rules below see a
    # link or emphasis that wraps code whole but never touch the code itself.
    code = []

    def hold(match):
        code.append(match.group(2))
        return f"\x00{len(code) - 1}\x00"

    # An escaped backtick is text, not a code fence. A code span opens and
    # closes with backtick runs of the same length.
    text = heading.strip().replace("\\`", "\x01")
    text = re.sub(r"(?<!`)(`+)(?!`)(.+?)(?<!`)\1(?!`)", hold, text)
    text = re.sub(r"!?\[([^\]]*)\]\([^)]*\)", r"\1", text)
    text = re.sub(r"<!--.*?-->", "", text)
    # Only real tags: a letter or "/" right after "<", so a comparison such as
    # "a < b and c > d" is text, not a tag. A tag goes whole, attributes and
    # any backticks inside them included.
    text = re.sub(r"</?[A-Za-z][A-Za-z0-9-]*(?:\s[^<>]*)?/?>", "", text)
    text = re.sub(r"(?<![\w_])(_{1,2})(?=\S)(.+?)(?<=\S)\1(?![\w_])", r"\2", text)
    text = re.sub(r"\x00(\d+)\x00", lambda m: code[int(m.group(1))], text)
    return re.sub(r"[^\w\- ]", "", text.lower()).replace(" ", "-")


def anchors(text):
    """The anchors in a document: HTML anchors, and heading anchors with
    GitHub's numeric suffixes for repeated headings."""
    found = set(HTML_ANCHOR.findall(text))
    seen = {}
    for _, line in content_lines(text):
        match = HEADING.match(line)
        if match:
            base = slug(match.group(1))
            count = seen.get(base, 0)
            seen[base] = count + 1
            found.add(base if count == 0 else f"{base}-{count}")
    return found


def unresolved(bundle, href):
    """Whether a bundle-relative href names a missing file, or an anchor
    that the file does not have."""
    path, _, fragment = href.partition("#")
    target = bundle / path
    if not target.is_file():
        return True
    return bool(fragment) and fragment not in anchors(target.read_text(encoding="utf-8"))


def index_errors(bundle, questions):
    """Every relative link a question puts in the generated index must resolve
    from the register."""
    errors = []
    for q in questions:
        cells = f"[{q.ref}]({q.ref}) {deferred_cell(q)} {q.index_text}"
        for match in LINK.finditer(cells):
            href = match.group(2)
            if not (EXTERNAL.match(href) or href.startswith("/")) and unresolved(bundle, href):
                errors.append(f"{q.path}:{q.line}: {q.qid} link {href} does not resolve from {REGISTER}")
    return errors


def holds(question, target):
    """Whether a question names `target`. A change also carries the questions
    scoped to its own documents (`this document`, or a document path). A
    document step, such as `roadmap.md#broader-rollout`, also carries the
    questions that block its whole document (`this document`, or the path
    without an anchor)."""
    document, _, step = target.partition("#")
    return any(
        t == target
        or own_change(t.partition("#")[0]) == target
        or (step and t == document)
        for t in question.targets
    )


def documents(bundle):
    for path in sorted(bundle.rglob("*.md")):
        if path.is_file() and path.name not in RESERVED:
            yield path.relative_to(bundle).as_posix(), path


def content_lines(text):
    """Yields (line number, line) outside fenced code and the generated index."""
    fence = None
    in_index = False
    for number, line in enumerate(text.splitlines(), 1):
        if in_index:
            if line.strip() == END:
                in_index = False
            continue
        match = FENCE.match(line)
        if fence:
            if match and match.group(1)[0] == fence[0] and len(match.group(1)) >= len(fence):
                fence = None
            continue
        if match:
            fence = match.group(1)
            continue
        if line.strip().startswith(BEGIN_PREFIX):
            in_index = True
            continue
        yield number, line


def tables(lines):
    """Yields (heading, header line number, header cells, rows) for each table,
    where heading is the text of the nearest heading above it. A table starts
    at a line that begins with a pipe, or, without outer pipes, at a line with
    a pipe followed by a delimiter row of as many cells. Its rows are the
    lines right after it that carry a pipe, up to a blank line or a line
    that starts another block (BLOCK_START)."""
    heading = ""
    i = 0
    while i < len(lines):
        number, line = lines[i]
        i += 1
        match = HEADING.match(line)
        if match:
            heading = match.group(1)
            continue
        if not has_pipe(line):
            continue
        header = split_row(line)
        delimiter = i < len(lines) and lines[i][0] == number + 1 and is_delimiter(lines[i][1])
        if not line.lstrip().startswith("|") and not (
            delimiter and has_pipe(lines[i][1]) and len(split_row(lines[i][1])) == len(header)
        ):
            continue
        if delimiter:
            i += 1
        rows = []
        while (
            i < len(lines)
            and lines[i][0] == lines[i - 1][0] + 1
            and has_pipe(lines[i][1])
            and not BLOCK_START.match(lines[i][1])
        ):
            rows.append(lines[i])
            i += 1
        yield heading, number, header, rows


def is_question_table(heading, header, rows):
    """A question table sits under an Open Questions heading, starts with ID
    and Question columns, or has a row with a question ID, whatever the rest
    of its header says."""
    return (
        heading.strip().lower() == "open questions"
        or [c.lower() for c in header[:2]] == ["id", "question"]
        or any(QUESTION_ID.search(split_row(row)[0]) for _, row in rows)
    )


def parse_questions(rel, text, errors):
    questions = []
    seen = set()
    refs = references(text)
    for heading, number, header, rows in tables(list(content_lines(text))):
        if not is_question_table(heading, header, rows):
            continue
        if header != COLUMNS:
            errors.append(f"{rel}:{number}: open-questions table must have exactly the columns: {' | '.join(COLUMNS)}; found: {' | '.join(header)}")
            continue
        for row_number, row in rows:
            question = parse_row(rel, row_number, split_row(row), refs, errors)
            if question is None:
                continue
            if question.qid in seen:
                errors.append(f"{rel}:{row_number}: duplicate question ID {question.qid}")
            seen.add(question.qid)
            questions.append(question)
    return questions


def parse_row(rel, number, cells, refs, errors):
    where = f"{rel}:{number}"
    if len(cells) != len(COLUMNS):
        errors.append(f"{where}: row has {len(cells)} cells, expected {len(COLUMNS)}")
        return None
    id_cell, text, level, blocks, resolution, deferred, approval = cells
    match = ID_CELL.match(id_cell)
    if not match or match.group(1) != match.group(2).lower():
        errors.append(f'{where}: ID cell must start with its anchor, like <a name="oq-3"></a>OQ-3; found "{id_cell}"')
        return None
    qid, anchor = match.group(2), match.group(1)
    level = level.lower()
    resolution = resolution.lower()
    ok = True
    if not text:
        errors.append(f"{where}: {qid} has no question text")
        ok = False
    if level not in LEVELS:
        errors.append(f"{where}: {qid} blocking level must be one of: {', '.join(LEVELS)}")
        ok = False
    if resolution not in RESOLUTIONS:
        errors.append(f"{where}: {qid} resolution must be one of: {', '.join(RESOLUTIONS)}")
        ok = False
    deferred = "" if deferred in EMPTY else deferred
    approval = "" if approval in EMPTY else approval
    deferred_ref = None
    if deferred:
        href = single_link(deferred, refs) or ""
        if EXTERNAL.match(href) or not QUESTION_FRAGMENT.match(href.partition("#")[2]):
            errors.append(f"{where}: {qid} Deferred to must be a link to the target question's row, like [label](path/to/doc.md#oq-1); found \"{deferred}\"")
            ok = False
        else:
            deferred_ref = bundle_relative(rel, href)
        match = APPROVAL.match(approval)
        if not match:
            errors.append(f"{where}: {qid} is deferred, so its approval must give the date and where it was given, like \"2026-11-18, https://github.com/org/repo/pull/12#pullrequestreview-1\"")
            ok = False
        else:
            try:
                datetime.date.fromisoformat(match.group(1))
            except ValueError:
                errors.append(f"{where}: {qid} approval date {match.group(1)} is not a real date")
                ok = False
            if not APPROVAL_WHERE.search(match.group(2)):
                errors.append(f"{where}: {qid} approval must say where it was given with a link to the comment or review, or an issue or PR number such as #123; found \"{match.group(2)}\"")
                ok = False
    if approval and not deferred:
        errors.append(f"{where}: {qid} records an approval but no deferral target")
        ok = False
    targets = []
    for token in (t.strip() for t in blocks.split(",")):
        if token in EMPTY:
            continue
        if token.lower() == "this change":
            change = own_change(rel)
            if change is None:
                errors.append(f"{where}: {qid} blocks \"this change\" but the document is not in a change directory; name the target")
                ok = False
                continue
            targets.append(change)
        elif token.lower() == "this document":
            targets.append(rel)
        else:
            href = single_link(token, refs)
            targets.append(bundle_relative(rel, href) if href else token)
    if not targets and ok:
        errors.append(f"{where}: {qid} must name what it blocks")
        ok = False
    if resolution == "measurement after shipping" and level in LEVELS:
        if level in ("design", "implementation"):
            errors.append(f"{where}: {qid} is answered by measurement after shipping, so it can't block ratification or the handoff; classify it as none yet or as release-level for a later delivery-plan step")
            ok = False
        elif level == "release" and not all(is_plan_step(t) for t in targets):
            errors.append(f"{where}: {qid} is answered by measurement after shipping, so it can't block the ship decision it measures; as a release question it must name only a later delivery-plan step, by path and anchor outside any change's documents, such as roadmap.md#step; or classify it as none yet")
            ok = False
    if not ok:
        return None
    text_links = [bundle_relative(rel, h) for h in text_hrefs(text, refs) if not EXTERNAL.match(h)]
    return Question(rel, number, qid, anchor, text, level, targets, resolution, deferred, approval,
                    deferred_ref, text_links, rebase_text(rel, text, refs))


def check_links(bundle, rel, text, errors, pending=frozenset()):
    """Every inline link or reference definition to a question anchor must
    resolve. In a document in a pending folder, only the links that point
    out of the pending folders are checked."""
    skipped = in_pending(rel, pending)
    for number, line in content_lines(text):
        definition = REF_DEF.match(line)
        hrefs = [definition.group(2)] if definition else [m.group(2) for m in LINK.finditer(line)]
        for href in hrefs:
            if "#oq-" not in href or EXTERNAL.match(href):
                continue
            if skipped and in_pending(bundle_relative(rel, href), pending):
                continue
            path, _, fragment = href.partition("#")
            target = (bundle / rel).parent / path if path else bundle / rel
            anchor = f'<a name="{fragment}"></a>'
            if not target.is_file() or anchor not in target.read_text(encoding="utf-8"):
                errors.append(f"{rel}:{number}: link {href} does not resolve")


def scan(bundle, pending=frozenset()):
    """Reads every question and checks the tables and question links. The
    tables of the pending folders are read without validation: a valid one
    is indexed, an invalid one is passed over."""
    errors = []
    questions = []
    for rel, path in documents(bundle):
        if is_snapshot(rel):
            continue
        text = path.read_text(encoding="utf-8")
        if not is_archived(rel):
            questions.extend(parse_questions(rel, text, [] if in_pending(rel, pending) else errors))
        if is_archived_original(bundle, rel):
            continue
        check_links(bundle, rel, text, errors, pending)
    questions.sort(key=lambda q: (q.path, q.number))
    check_deferrals(questions, errors)
    check_targets(bundle, questions, errors, pending)
    return questions, errors


def is_document_target(target):
    """Whether a Blocks target names a document, or a step in one, rather
    than a change: it has an anchor, or its path is a Markdown file."""
    path, hash_sign, _ = target.partition("#")
    return bool(hash_sign) or path.endswith(".md")


def target_problem(bundle, target):
    """Why a document target does not resolve, or None if it does."""
    if not is_document_target(target) or EXTERNAL.match(target):
        return None
    if unresolved(bundle, target):
        return (f"{target} does not resolve: no such document, or no such heading or anchor in it; "
                "when a heading is renamed or a document moves, update the Blocks cells that name it in the same PR")
    return None


def check_targets(bundle, questions, errors, pending):
    """A Blocks target that names a document or a step in one must resolve,
    so renaming a heading or moving a document never silently clears a
    block. A row in a pending folder that names a document in the pending
    folders is not checked, like its links."""
    for q in questions:
        for target in q.targets:
            if in_pending(q.path, pending) and in_pending(target, pending):
                continue
            problem = target_problem(bundle, target)
            if problem:
                errors.append(f"{q.path}:{q.line}: {q.qid} blocks {problem}")


def check_deferrals(questions, errors):
    """A deferral counts only when its target row is open and links back, and
    the chain of deferrals it starts ends in an open row without looping."""
    live = {q.ref: q for q in questions}
    for q in questions:
        if not q.deferred_ref:
            continue
        where = f"{q.path}:{q.line}: {q.qid}"
        target = live.get(q.deferred_ref)
        if target is None:
            errors.append(f"{where} is deferred to {q.deferred_ref}, which is not an open question outside the change archive and the foundation snapshots")
            continue
        if q.ref not in target.text_links:
            errors.append(f"{where} is deferred to {target.ref}, which does not link back; end its Question cell with \"Deferred from [<label>](<path to {q.ref}>).\"")
        chain = [q.ref]
        step = target
        while step is not None and step.deferred_ref and step.ref not in chain:
            chain.append(step.ref)
            step = live.get(step.deferred_ref)
        if step is not None and step.ref in chain:
            errors.append(f"{where} is deferred in a cycle, {' -> '.join(chain + [step.ref])}; a chain of deferrals must end in a question that is still open")


def deferred_cell(question):
    target = question.deferred_ref
    return f"[{target}]({target})" if target else "—"


def render_index(questions):
    lines = [BEGIN]
    if questions:
        lines.append("| Question | Blocking level | Blocks | Deferred to | Text |")
        lines.append("|----------|----------------|--------|-------------|------|")
        for q in questions:
            lines.append(
                f"| [{q.ref}]({q.ref}) | {q.level} | {', '.join(q.targets)} | "
                f"{deferred_cell(q)} | {q.index_text} |"
            )
    else:
        lines.append("No open or deferred questions.")
    lines.append(END)
    return "\n".join(lines)


def with_index(register_text, index):
    lines = register_text.splitlines()
    start = next((i for i, l in enumerate(lines) if l.strip().startswith(BEGIN_PREFIX)), None)
    if start is not None:
        end = next((i for i in range(start + 1, len(lines)) if lines[i].strip() == END), None)
        if end is None:
            raise ValueError(f"{REGISTER}: index begin marker has no end marker ({END})")
        lines[start:end + 1] = index.splitlines()
        return "\n".join(lines) + "\n"
    return register_text.rstrip("\n") + "\n\n## Index\n\n" + index + "\n"


def fail(messages):
    for message in messages:
        print(message, file=sys.stderr)
    return 1


def main(argv=None):
    parser = argparse.ArgumentParser(description="Open questions in a product OKF bundle.")
    sub = parser.add_subparsers(dest="command", required=True)
    commands = [sub.add_parser(name) for name in ("index", "check", "blocking")]
    for command in commands:
        command.add_argument(
            "--pending",
            action="append",
            default=[],
            metavar="FEATURE",
            help=(
                "features/FEATURE/ is still in the 0.1.0 layout and awaits modernization: "
                "its tables are not validated and the rows of tables still in the 0.1.0 format are skipped; "
                "valid rows there still count; repeatable"
            ),
        )
        command.add_argument("bundle", type=Path)
    commands[2].add_argument("target")
    commands[2].add_argument("--level", required=True, choices=LEVELS[:3])
    args = parser.parse_args(argv)

    bundle = args.bundle
    if not bundle.is_dir():
        return fail([f"{bundle}: not a directory"])
    register = bundle / REGISTER
    if not register.is_file():
        return fail([f"{register}: missing; run the product-development skill's scripts/init.sh to scaffold it"])
    pending = frozenset(args.pending)
    for name in sorted(pending):
        problem = pending_problem(bundle, name)
        if problem:
            fail([f"open-questions.py: --pending {name}: {problem}; name only feature folders still in the 0.1.0 layout"])
            return 2

    questions, errors = scan(bundle, pending)
    if errors:
        return fail(errors)

    if args.command == "blocking":
        problem = target_problem(bundle, args.target)
        if problem:
            return fail([f"open-questions.py: target {problem}"])
        holding = LEVELS[: LEVELS.index(args.level) + 1] + ["none yet"]
        held = [q for q in questions if holds(q, args.target) and not q.deferred and q.level in holding]
        for q in held:
            print(f"{q.ref}  {q.level}  {q.text}")
        if held:
            return 1
        print(f"No open question holds {args.target} at the {args.level} check.")
        return 0

    errors = index_errors(bundle, questions)
    if errors:
        return fail(errors)
    index = render_index(questions)
    current = register.read_text(encoding="utf-8")
    try:
        updated = with_index(current, index)
    except ValueError as error:
        return fail([str(error)])
    if args.command == "check":
        if updated != current:
            return fail([f"{register}: index is stale; run open-questions.py index {bundle} from the installed skill"])
        return 0
    if updated != current:
        register.write_text(updated, encoding="utf-8")
    print(f"Indexed {len(questions)} open or deferred question(s) in {register}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
