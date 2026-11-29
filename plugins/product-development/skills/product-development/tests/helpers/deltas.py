#!/usr/bin/env python3
"""Test helper: apply the change and delta contract to a feature bundle.

This is test support for the feature-evolution suite, not a skill script.
It follows references/changes-and-deltas.md mechanically so the fixture can
prove the contract holds: the overlap check, the base check, and the parts
of canonization that touch files (apply deltas, move stories and scenarios,
archive the change). The canonization workflow itself is an agent workflow.

Usage:
  deltas.py overlap CHANGE_DIR CHANGE_DIR [CHANGE_DIR ...]
  deltas.py base-check FEATURE_DIR CHANGE_DIR [--deltas DIR]
  deltas.py canonize FEATURE_DIR CHANGE --date YYYY-MM-DD [--deltas DIR]

Exit status: 0 on success, 1 when a check finds a problem (nothing is
changed), 2 on bad input.
"""

import argparse
import re
import shutil
import sys
from pathlib import Path

UNIT_ID = r"[A-Z][A-Z0-9]*-[0-9]+"
HEADING = re.compile(r"^(#{1,6}) (.*?)\s*$")
UNIT_HEADING = re.compile(r"^(#{1,6}) (" + UNIT_ID + r")(?: .*)?$")
FILE_UNIT = re.compile(r"^(scenarios|stories)/[^/]+$")
FENCE_OPEN = re.compile(r"^(~{3,}|`{3,})[^`~]*$")
SECTIONS = ("ADDED", "MODIFIED", "REMOVED")
NOT_SPEC = {"log.md", "index.md", "README.md", "AGENTS.md"}


class InputError(Exception):
    pass


def normalize(text):
    """Unit text compared ignoring trailing whitespace and blank edges."""
    lines = [line.rstrip() for line in text.strip("\n").split("\n")]
    while lines and not lines[-1]:
        lines.pop()
    while lines and not lines[0]:
        lines.pop(0)
    return "\n".join(lines)


def split_front_matter(text):
    if text.startswith("---\n"):
        end = text.index("\n---\n", 4)
        return text[: end + 5], text[end + 5 :]
    return "", text


# --- Deltas ---


def parse_delta(path):
    """Return the entries of one delta file.

    Each entry: {"section", "unit", "kind" ("id" or "file"), "fields"}, where
    fields maps a label ("Text", "Base text", "New text", "Section") to its
    value. Fenced values keep their exact content.
    """
    _, body = split_front_matter(path.read_text())
    entries = []
    section = None
    entry = None
    label = None
    fence = None
    closed = None
    buf = []
    for line in body.split("\n"):
        if fence is not None:
            # CommonMark: the payload closes at a run of the fence character
            # at least as long as the opening run, and nothing else.
            if re.fullmatch(re.escape(fence[0]) + "{" + str(len(fence)) + r",}\s*", line):
                entry["fields"][label] = "\n".join(buf)
                closed = f"{entry['section']} {entry['unit']} '{label}'"
                fence, label, buf = None, None, []
            else:
                buf.append(line)
            continue
        if closed and line.strip():
            if not (line.startswith("#") or re.match(r"^(Section: |Text:$|Base text:$|New text:$)", line)):
                raise InputError(
                    f"{path}: text after the closing fence of {closed}; "
                    "make the outer fence longer than any fence inside the unit"
                )
            closed = None
        if line.startswith("## "):
            name = line[3:].strip()
            section = name if name in SECTIONS else None
            entry = None
            continue
        if section is None:
            continue
        if line.startswith("### "):
            unit = line[4:].strip()
            if re.fullmatch(UNIT_ID, unit):
                kind = "id"
            elif FILE_UNIT.match(unit):
                kind = "file"
            else:
                raise InputError(f"{path}: entry '{unit}' is neither a unit ID nor a file unit")
            entry = {"section": section, "unit": unit, "kind": kind, "fields": {}}
            entries.append(entry)
            continue
        if entry is None:
            continue
        m = re.match(r"^Section: (.+)$", line)
        if m:
            entry["fields"]["Section"] = m.group(1).strip()
            continue
        m = re.match(r"^(Text|Base text|New text):$", line)
        if m:
            label = m.group(1)
            continue
        m = FENCE_OPEN.match(line)
        if m and label:
            fence, buf = m.group(1), []
            continue
    if fence is not None:
        raise InputError(f"{path}: unterminated fence")
    for e in entries:
        need = {
            ("ADDED", "id"): ("Section", "Text"),
            ("MODIFIED", "id"): ("Base text", "New text"),
            ("REMOVED", "id"): ("Base text",),
            ("ADDED", "file"): (),
            ("MODIFIED", "file"): ("Base text",),
            ("REMOVED", "file"): ("Base text",),
        }[(e["section"], e["kind"])]
        for field in need:
            if field not in e["fields"]:
                raise InputError(f"{path}: {e['section']} {e['unit']} lacks '{field}'")
        if e["kind"] == "id" and ("Text" in e["fields"] or "New text" in e["fields"]):
            text = e["fields"].get("Text") or e["fields"].get("New text")
            m = UNIT_HEADING.match(text.split("\n", 1)[0])
            if not m or m.group(2) != e["unit"]:
                raise InputError(f"{path}: text for {e['unit']} does not start with its heading")
    return entries


def file_units(deltas):
    """Map each whole-file unit's path to (section, text), where text is the
    Text or New text a reconciled entry carries for a split file, or None."""
    units = {}
    for delta in deltas:
        for e in parse_delta(delta):
            if e["kind"] == "file":
                units[e["unit"]] = (e["section"], e["fields"].get("Text", e["fields"].get("New text")))
    return units


def delta_files(change_dir, deltas_dir=None):
    d = Path(deltas_dir) if deltas_dir else Path(change_dir) / "deltas"
    files = sorted(d.glob("*.delta.md"))
    if not files:
        raise InputError(f"no deltas in {d}")
    return files


def target_name(delta_path):
    return delta_path.name[: -len(".delta.md")] + ".md"


# --- Feature spec ---


def spec_docs(feature_dir):
    return sorted(p for p in Path(feature_dir).glob("*.md") if p.name not in NOT_SPEC)


def find_units(lines):
    """Map unit ID -> (start, end) line indexes, end exclusive."""
    units = {}
    for i, line in enumerate(lines):
        m = UNIT_HEADING.match(line)
        if not m:
            continue
        level = len(m.group(1))
        end = len(lines)
        for j in range(i + 1, len(lines)):
            h = HEADING.match(lines[j])
            if h and len(h.group(1)) <= level:
                end = j
                break
        units[m.group(2)] = (i, end)
    return units


def all_unit_ids(feature_dir):
    ids = {}
    for doc in spec_docs(feature_dir):
        for uid in find_units(doc.read_text().split("\n")):
            ids[uid] = doc.name
    return ids


def section_matches(lines, anchor):
    """Line indexes of the headings an ADDED entry's Section names.

    The anchor is a heading title, or a heading path such as
    "Guests > Requirements" that ends at the heading.
    """
    want = [part.strip() for part in anchor.split(">")]
    stack, matches = [], []
    for i, line in enumerate(lines):
        h = HEADING.match(line)
        if not h:
            continue
        level = len(h.group(1))
        while stack and stack[-1][0] >= level:
            stack.pop()
        stack.append((level, h.group(2)))
        if [title for _, title in stack][-len(want):] == want:
            matches.append(i)
    return matches


def section_parents(lines, at):
    """Indexes of the heading at `at` and its parent headings, outermost
    first, without the document title."""
    chain = [at]
    level = len(HEADING.match(lines[at]).group(1))
    for i in range(at - 1, -1, -1):
        h = HEADING.match(lines[i])
        if h and 1 < len(h.group(1)) < level:
            chain.insert(0, i)
            level = len(h.group(1))
    return chain


def unit_text(lines, span):
    return normalize("\n".join(lines[span[0] : span[1]]))


# --- Checks ---


def overlap(change_dirs):
    touched = {}
    for change in change_dirs:
        name = Path(change).name
        for delta in delta_files(change):
            for e in parse_delta(delta):
                verb = {"ADDED": "adds", "MODIFIED": "modifies", "REMOVED": "removes"}[e["section"]]
                touched.setdefault(e["unit"], []).append(f"{name} {verb}")
    found = {u: who for u, who in touched.items() if len(who) > 1}
    for unit in sorted(found):
        print(f"{unit}: {'; '.join(found[unit])}")
    if not found:
        print("no overlap")
    return 1 if found else 0


def base_check(feature_dir, change_dir, deltas_dir=None):
    feature = Path(feature_dir)
    problems = []
    ids = all_unit_ids(feature)
    for delta in delta_files(change_dir, deltas_dir):
        target = feature / target_name(delta)
        lines = target.read_text().split("\n") if target.exists() else []
        units = find_units(lines)
        for e in parse_delta(delta):
            unit, section = e["unit"], e["section"]
            if e["kind"] == "file":
                current = feature / unit
                if section == "ADDED":
                    if current.exists():
                        problems.append(f"{unit}: added, but the file already exists at the feature root")
                elif not current.exists():
                    problems.append(f"{unit}: {section.lower()}, but the file is missing at the feature root")
                elif normalize(current.read_text()) != normalize(e["fields"]["Base text"]):
                    problems.append(f"{unit}: base text differs from the feature root")
                continue
            if section == "ADDED":
                if unit in ids:
                    problems.append(f"{unit}: added, but {ids[unit]} already has {unit}")
                anchor = e["fields"]["Section"]
                found = section_matches(lines, anchor)
                if not found and ">" in anchor:
                    problems.append(f"{unit}: section '{anchor}' names no heading in {target.name}")
                if len(found) > 1:
                    example = " > ".join(
                        [HEADING.match(lines[j]).group(2) for j in section_parents(lines, found[0])]
                    )
                    problems.append(
                        f"{unit}: section '{anchor}' matches {len(found)} headings in {target.name}; "
                        f"name it by its heading path, such as '{example}'"
                    )
            elif unit not in units:
                problems.append(f"{unit}: {section.lower()}, but {target.name} has no {unit}")
            elif unit_text(lines, units[unit]) != normalize(e["fields"]["Base text"]):
                problems.append(f"{unit}: base text differs from {target.name}")
    for p in problems:
        print(p)
    return 1 if problems else 0


# --- Canonization ---


def apply_delta(target, entries):
    lines = target.read_text().split("\n") if target.exists() else []
    for e in entries:
        if e["kind"] != "id":
            continue
        units = find_units(lines)
        if e["section"] == "MODIFIED":
            s, t = units[e["unit"]]
            lines[s:t] = e["fields"]["New text"].split("\n") + [""]
        elif e["section"] == "REMOVED":
            s, t = units[e["unit"]]
            del lines[s:t]
        else:
            new = e["fields"]["Text"].split("\n")
            title = e["fields"]["Section"]
            found = section_matches(lines, title)
            if len(found) > 1:
                raise InputError(f"section '{title}' is ambiguous in {target.name}")
            at = None
            if found:
                i = found[0]
                level = len(HEADING.match(lines[i]).group(1))
                at = len(lines)
                for j in range(i + 1, len(lines)):
                    h2 = HEADING.match(lines[j])
                    if h2 and len(h2.group(1)) <= level:
                        at = j
                        break
            if at is None:
                lines += ["", "## " + title, ""] if lines else ["## " + title, ""]
                at = len(lines)
            while at > 0 and lines[at - 1] == "":
                at -= 1
            lines[at:at] = [""] + new + [""]
    text = "\n".join(lines)
    text = re.sub(r"\n{3,}", "\n\n", text).rstrip("\n") + "\n"
    target.write_text(text)


def canonize(feature_dir, change, date, deltas_dir=None):
    feature = Path(feature_dir)
    change_dir = feature / "changes" / change
    if not change_dir.is_dir():
        raise InputError(f"no change {change_dir}")
    archive = feature / "changes" / "archive" / f"{date}-{change}"
    if archive.exists():
        raise InputError(f"{archive} already exists")

    if base_check(feature, change_dir, deltas_dir):
        print(f"base check failed: rebase the deltas of {change} before canonizing")
        return 1

    # Every story and scenario file the change holds is a whole-file unit
    # of its ratified deltas. Canonization moves only the files its
    # reconciled deltas list; a file the accounting deferred stays with the
    # archived change.
    ratified = file_units(delta_files(change_dir))
    reconciled = file_units(delta_files(change_dir, deltas_dir))
    held = []
    for sub in ("stories", "scenarios"):
        d = change_dir / sub
        held += [f"{sub}/{f.name}" for f in sorted(d.iterdir())] if d.is_dir() else []
    for rel in held:
        if ratified.get(rel, ("",))[0] not in ("ADDED", "MODIFIED"):
            print(f"{rel}: the change holds this file, but its deltas do not list it")
            return 1
    writes, deferred = [], []
    for rel, (section, text) in reconciled.items():
        if section == "REMOVED":
            continue
        if text is None and rel not in held:
            print(f"{rel}: the deltas list this file, but the change does not hold it")
            return 1
        writes.append((rel, text))
    for rel in held:
        if rel not in reconciled:
            deferred.append(rel)

    for delta in delta_files(change_dir, deltas_dir):
        apply_delta(feature / target_name(delta), parse_delta(delta))
    for rel, (section, _) in reconciled.items():
        if section == "REMOVED":
            (feature / rel).unlink()
    for rel, text in writes:
        dest = feature / rel
        dest.parent.mkdir(parents=True, exist_ok=True)
        if text is None:
            shutil.move(str(change_dir / rel), str(dest))
        else:
            # A split file: the reconciled entry carries the shipped part, and
            # the change's file, with the deferred part, is archived.
            dest.write_text(text.rstrip("\n") + "\n")
    for sub in ("stories", "scenarios"):
        d = change_dir / sub
        if d.is_dir() and not any(d.iterdir()):
            d.rmdir()

    archive.parent.mkdir(parents=True, exist_ok=True)
    shutil.move(str(change_dir), str(archive))
    for doc in archive.rglob("*.md"):
        front, body = split_front_matter(doc.read_text())
        if front:
            doc.write_text(front.replace("\nstatus: stable\n", "\nstatus: deprecated\n") + body)
    for rel in deferred:
        print(f"deferred: {rel} stays in {archive.relative_to(feature)}")
    print(f"canonized {change} into {feature.name}; archived as {archive.relative_to(feature)}")
    return 0


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sub = parser.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("overlap")
    p.add_argument("changes", nargs="+")
    p = sub.add_parser("base-check")
    p.add_argument("feature")
    p.add_argument("change")
    p.add_argument("--deltas")
    p = sub.add_parser("canonize")
    p.add_argument("feature")
    p.add_argument("change")
    p.add_argument("--date", required=True)
    p.add_argument("--deltas")
    args = parser.parse_args(argv)
    try:
        if args.cmd == "overlap":
            return overlap(args.changes)
        if args.cmd == "base-check":
            return base_check(args.feature, args.change, args.deltas)
        if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", args.date):
            raise InputError("--date must be YYYY-MM-DD")
        return canonize(args.feature, args.change, args.date, args.deltas)
    except InputError as err:
        print(f"error: {err}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
