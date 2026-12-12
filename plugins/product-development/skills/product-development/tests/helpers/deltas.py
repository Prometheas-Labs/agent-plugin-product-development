#!/usr/bin/env python3
"""Test helper: apply the change and delta contract to a feature bundle.

This is test support for the feature-evolution suite, not a skill script.
It follows references/changes-and-deltas.md mechanically so the fixture can
prove the contract holds: the overlap check, the base check, and the parts
of canonization that touch files (apply deltas, move stories and scenarios,
archive the change). The canonization workflow itself is an agent workflow.

A change directory is features/{feature}/changes/{change}/ or
shaping/{feature}--{change}/; its path names the feature that owns it. A
change is identified by its feature and name.
A delta in deltas/{feature-id}/ targets another feature, a sibling of
FEATURE_DIR.

App-local scenario files sit outside the bundle, at paths from the
repository root. Deferring one needs --repo, the repository root, and
--promoted, the promotion PR's merge commit.

Usage:
  deltas.py overlap CHANGE_DIR [CHANGE_DIR ...]
  deltas.py base-check FEATURE_DIR CHANGE_DIR [--deltas DIR]
  deltas.py canonize FEATURE_DIR CHANGE --date YYYY-MM-DD [--deltas DIR]
                     [--repo DIR --promoted REV]

Exit status: 0 on success, 1 when a check finds a problem (nothing is
changed), 2 on bad input.
"""

import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

UNIT_ID = r"[A-Z][A-Z0-9]*-[0-9]+"
HEADING = re.compile(r"^(#{1,6}) (.*?)\s*$")
UNIT_HEADING = re.compile(r"^(#{1,6}) (" + UNIT_ID + r")(?: .*)?$")
FILE_UNIT = re.compile(r"^(scenarios|stories)/[^/]+$")
APP_LOCAL = re.compile(r"^apps/[^/\s]+/docs/features/[^/\s]+/scenarios/[^/\s]+\.feature$")
APP_SECTION = "App-local scenario files"
FENCE_OPEN = re.compile(r"^(~{3,}|`{3,})[^`~]*$")
SECTIONS = ("ADDED", "MODIFIED", "REMOVED")
RESERVED = {"index.md", "log.md"}  # OKF reserved files: never a unit
NOT_SPEC = RESERVED | {"README.md", "AGENTS.md"}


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


def split_front_matter(text, where="document"):
    if text.startswith("---\n"):
        end = text.find("\n---\n", 3)
        if end < 0:
            raise InputError(f"{where}: front matter opens with '---' but has no closing '---' line")
        return text[: end + 5], text[end + 5 :]
    return "", text


# --- Deltas ---


def parse_delta(path):
    """Return the entries of one delta file.

    Each entry: {"section", "unit", "kind" ("id" or "file"), "fields"}, where
    fields maps a label ("Text", "Base text", "New text", "Section") to its
    value. Fenced values keep their exact content.
    """
    if target_name(path) in RESERVED:
        raise InputError(f"{path}: targets {target_name(path)}, a reserved OKF file, not a facet spec")
    _, body = split_front_matter(path.read_text(), path)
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
            section = name if name in SECTIONS + ("DOCUMENT", APP_SECTION) else None
            entry = None
            if section == "DOCUMENT":
                # The whole document: its front matter, title and summary for
                # a document the delta writes, or all of it for a rewrite.
                entry = {"section": section, "unit": "DOCUMENT", "kind": "doc", "fields": {}}
                entries.append(entry)
            continue
        if section is None:
            continue
        if line.startswith("### ") and section != "DOCUMENT":
            unit = line[4:].strip()
            if section == APP_SECTION:
                if not APP_LOCAL.match(unit):
                    raise InputError(f"{path}: app-local entry '{unit}' is not an apps/{{surface}}/docs/features/{{feature}}/scenarios/ path")
                kind = "app"
            elif re.fullmatch(UNIT_ID, unit):
                kind = "id"
            elif FILE_UNIT.match(unit):
                if unit.split("/", 1)[1] in RESERVED:
                    raise InputError(
                        f"{path}: entry '{unit}' is a reserved OKF file, not a file unit; "
                        "list the story or scenario files themselves"
                    )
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
    docs = [e for e in entries if e["kind"] == "doc"]
    if len(docs) > 1:
        raise InputError(f"{path}: more than one DOCUMENT section")
    for e in docs:
        fields = set(e["fields"])
        if fields == {"Base text", "New text"}:
            if len(entries) > 1:
                raise InputError(f"{path}: a delta that rewrites its whole document holds no other entries")
        elif fields != {"Text"}:
            raise InputError(f"{path}: DOCUMENT holds Text, or Base text and New text")
        text = e["fields"].get("Text", e["fields"].get("New text"))
        front, _ = split_front_matter(text + "\n", f"{path}: DOCUMENT text")
        missing = [k for k in ("type", "title", "description", "status") if not re.search(rf"^{k}: ", front, re.M)]
        if missing:
            raise InputError(f"{path}: DOCUMENT text lacks front matter: {', '.join(missing)}")
    for e in entries:
        if e["kind"] == "app":
            if "Base text" in e["fields"] and "Text" in e["fields"]:
                raise InputError(f"{path}: app-local {e['unit']} holds New text, not Text, with its base text")
            continue
        if e["kind"] == "doc":
            continue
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
            text = e["fields"]["Text"] if "Text" in e["fields"] else e["fields"]["New text"]
            m = UNIT_HEADING.match(text.split("\n", 1)[0])
            if not m or m.group(2) != e["unit"]:
                raise InputError(f"{path}: text for {e['unit']} does not start with its heading")
    return entries


def delta_files(change_dir, deltas_dir=None):
    """Return (delta path, qualifier) pairs. A delta directly in deltas/
    targets the change's own feature (qualifier None); a delta in
    deltas/{feature-id}/ targets that feature."""
    d = Path(deltas_dir) if deltas_dir else Path(change_dir) / "deltas"
    files = [(p, None) for p in sorted(d.glob("*.delta.md"))]
    files += [(p, p.parent.name) for p in sorted(d.glob("*/*.delta.md"))]
    if not files:
        raise InputError(f"no deltas in {d}")
    return files


def target_name(delta_path):
    return delta_path.name[: -len(".delta.md")] + ".md"


def prefix(qualifier):
    return f"{qualifier}/" if qualifier else ""


def feature_of(feature, qualifier):
    """The feature directory a delta with this qualifier targets."""
    return feature.parent / qualifier if qualifier else feature


def change_feature(change_dir):
    """The feature that owns a change: features/{feature}/changes/{change}/
    or shaping/{feature}--{change}/."""
    p = Path(change_dir).resolve()
    if p.parent.name == "changes":
        return p.parent.parent.name
    if "--" in p.name:
        return p.name.split("--", 1)[0]
    raise InputError(f"{change_dir}: cannot tell which feature owns this change")


def change_name(change_dir):
    return Path(change_dir).resolve().name.split("--", 1)[-1]


def file_units(deltas):
    """Map each whole-file unit, as (qualifier, path), to (section, text),
    where text is the Text or New text a reconciled entry carries for a
    changed, rebased or split file, or None."""
    units = {}
    for delta, q in deltas:
        for e in parse_delta(delta):
            if e["kind"] == "file":
                text = e["fields"].get("Text", e["fields"].get("New text"))
                units[(q, e["unit"])] = (e["section"], text)
    return units


# --- Feature spec ---


def spec_docs(feature_dir):
    return sorted(p for p in Path(feature_dir).glob("*.md") if p.name not in NOT_SPEC)


def headings(lines):
    """Map line index -> (level, title) for each ATX heading outside fenced
    code blocks. A heading inside a code example is text, not structure."""
    found, fence = {}, None
    for i, line in enumerate(lines):
        if fence is not None:
            if re.fullmatch(r" {0,3}" + re.escape(fence[0]) + "{" + str(len(fence)) + r",}\s*", line):
                fence = None
            continue
        m = re.match(r" {0,3}(~{3,}|`{3,})", line)
        if m and not (m.group(1)[0] == "`" and "`" in line[m.end() :]):
            fence = m.group(1)
            continue
        h = HEADING.match(line)
        if h:
            found[i] = (len(h.group(1)), h.group(2))
    return found


def section_end(lines, heads, at):
    """Index of the first heading after `at` at its level or higher."""
    level = heads[at][0]
    return next((j for j in sorted(heads) if j > at and heads[j][0] <= level), len(lines))


def find_units(lines):
    """Map unit ID -> (start, end) line indexes, end exclusive."""
    heads = headings(lines)
    units = {}
    for i in heads:
        m = UNIT_HEADING.match(lines[i])
        if m:
            units[m.group(2)] = (i, section_end(lines, heads, i))
    return units


def unit_id_list(lines):
    """Unit IDs in heading order, repeats kept."""
    heads = headings(lines)
    return [m.group(2) for i in sorted(heads) if (m := UNIT_HEADING.match(lines[i]))]


def duplicate_ids(feature, features):
    """Unit IDs that appear more than once in a feature's spec documents.
    `feature` is the change's feature in a trial canonization, so the
    documents read as they will after every delta is applied."""
    out = []
    for q in features:
        fdir = feature_of(feature, q)
        if not fdir.is_dir():
            continue
        where = {}
        for doc in spec_docs(fdir):
            for uid in unit_id_list(doc.read_text().split("\n")):
                where.setdefault(uid, []).append(doc.name)
        for uid, docs in sorted(where.items()):
            if len(docs) > 1:
                out.append(
                    f"{prefix(q)}{uid}: {len(docs)} units have this ID after canonization, in "
                    f"{', '.join(prefix(q) + d for d in docs)}; IDs are unique per feature"
                )
    return out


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
    for i, (level, title) in sorted(headings(lines).items()):
        while stack and stack[-1][0] >= level:
            stack.pop()
        stack.append((level, title))
        if [title for _, title in stack][-len(want):] == want:
            matches.append(i)
    return matches


def section_parents(lines, at):
    """Indexes of the heading at `at` and its parent headings, outermost
    first, without the document title."""
    heads = headings(lines)
    chain = [at]
    level = heads[at][0]
    for i in sorted((i for i in heads if i < at), reverse=True):
        if 1 < heads[i][0] < level:
            chain.insert(0, i)
            level = heads[i][0]
    return chain


def unit_text(lines, span):
    return normalize("\n".join(lines[span[0] : span[1]]))


# --- Checks ---


def overlap(change_dirs):
    # Units are keyed by the feature that holds them, so a delta against
    # another feature is compared with that feature's changes. Changes are
    # keyed by their feature and name: a name is unique only within its
    # feature.
    touched = {}
    owners = set()
    for change in change_dirs:
        owner = change_feature(change)
        owners.add(owner)
        name = (owner, change_name(change))
        for delta, q in delta_files(change):
            for e in parse_delta(delta):
                if e["kind"] == "doc":
                    unit = target_name(delta)
                    verb = "writes" if "Text" in e["fields"] else "rewrites"
                elif e["kind"] == "app":
                    unit, verb = e["unit"], "changes"
                else:
                    unit = e["unit"]
                    verb = {"ADDED": "adds", "MODIFIED": "modifies", "REMOVED": "removes"}[e["section"]]
                touched.setdefault((q or owner, unit), {}).setdefault(name, set()).add(verb)
    # Name units and changes with their feature whenever more than one
    # feature is involved.
    qualify = len(owners | {f for f, _ in touched}) > 1
    found = {}
    for (feat, unit), who in touched.items():
        if len(who) > 1:
            label = f"{feat}/{unit}" if qualify else unit
            found[label] = [
                f"{owner + '/' if qualify else ''}{name} "
                f"{'moves' if {'adds', 'removes'} <= verbs else ', '.join(sorted(verbs))}"
                for (owner, name), verbs in who.items()
            ]
    for label in sorted(found):
        print(f"{label}: {'; '.join(found[label])}")
    if not found:
        print("no overlap")
    return 1 if found else 0


def base_check(feature_dir, change_dir, deltas_dir=None):
    feature = Path(feature_dir)
    problems = []
    deltas = delta_files(change_dir, deltas_dir)
    # An ADDED ID the same change removes from the same feature is a unit
    # moving between facets: it keeps its ID.
    removed = {}
    for delta, q in deltas:
        for e in parse_delta(delta):
            if e["section"] == "REMOVED" and e["kind"] == "id":
                removed.setdefault(q, set()).add(e["unit"])
    # A split into a new feature: its promotion PR initialized the receiving
    # bundle like a first version, with a metadata-only overview and a log.
    for q in sorted({q for _, q in deltas if q and q != feature.name}):
        fdir = feature_of(feature, q)
        if not (fdir / f"{q}-spec.md").is_file() or not (fdir / "log.md").is_file():
            problems.append(
                f"{q}: the receiving bundle is missing its overview or log; "
                "the promotion PR initializes it like a first version"
            )
    if problems:
        for p in problems:
            print(p)
        return 1
    ids = {}
    for delta, q in deltas:
        fdir, pre = feature_of(feature, q), prefix(q)
        if q not in ids:
            ids[q] = all_unit_ids(fdir) if fdir.is_dir() else {}
        target = fdir / target_name(delta)
        name = pre + target.name
        entries = parse_delta(delta)
        doc = next((e for e in entries if e["kind"] == "doc"), None)
        if doc and "Text" in doc["fields"]:
            if target.exists():
                problems.append(f"{name}: the delta writes this document, but it already exists")
            lines = doc["fields"]["Text"].split("\n")
        elif doc:
            if not target.exists():
                problems.append(f"{name}: the delta rewrites this document, but it does not exist")
            elif normalize(target.read_text()) != normalize(doc["fields"]["Base text"]):
                problems.append(f"{name}: base text differs from the document")
            continue
        elif target.exists():
            lines = target.read_text().split("\n")
        else:
            lines = []
            if any(e["kind"] == "id" for e in entries):
                problems.append(f"{name}: the document does not exist, and the delta has no DOCUMENT entry to write it")
        units = find_units(lines)
        for e in entries:
            if e["kind"] in ("doc", "app"):
                continue
            unit, section = e["unit"], e["section"]
            label = pre + unit
            if e["kind"] == "file":
                current = fdir / unit
                if section == "ADDED":
                    if current.exists():
                        problems.append(f"{label}: added, but the file already exists at the feature root")
                elif not current.exists():
                    problems.append(f"{label}: {section.lower()}, but the file is missing at the feature root")
                elif normalize(current.read_text()) != normalize(e["fields"]["Base text"]):
                    problems.append(f"{label}: base text differs from the feature root")
                continue
            if section == "ADDED":
                if unit in ids[q] and unit not in removed.get(q, set()):
                    problems.append(f"{label}: added, but {pre}{ids[q][unit]} already has {unit}")
                anchor = e["fields"]["Section"]
                found = section_matches(lines, anchor)
                if not found and ">" in anchor:
                    problems.append(f"{label}: section '{anchor}' names no heading in {name}")
                if len(found) > 1:
                    heads = headings(lines)
                    example = " > ".join(heads[j][1] for j in section_parents(lines, found[0]))
                    problems.append(
                        f"{label}: section '{anchor}' matches {len(found)} headings in {name}; "
                        f"name it by its heading path, such as '{example}'"
                    )
            elif unit not in units:
                problems.append(f"{label}: {section.lower()}, but {name} has no {unit}")
            elif unit_text(lines, units[unit]) != normalize(e["fields"]["Base text"]):
                problems.append(f"{label}: base text differs from {name}")
    for p in problems:
        print(p)
    return 1 if problems else 0


# --- Canonization ---


def apply_delta(target, entries):
    if not any(e["kind"] in ("doc", "id") for e in entries):
        # Only whole-file units: the story and scenario moves carry them,
        # and the facet is left alone.
        return
    lines = target.read_text().split("\n") if target.exists() else []
    for e in sorted(entries, key=lambda e: e["kind"] != "doc"):
        if e["kind"] == "doc":
            if "New text" in e["fields"]:
                target.write_text(e["fields"]["New text"].rstrip("\n") + "\n")
                return
            lines = e["fields"]["Text"].split("\n")
            continue
        if e["kind"] != "id":
            continue
        units = find_units(lines)
        if e["section"] == "MODIFIED":
            s, t = units[e["unit"]]
            new = payload(e["fields"]["New text"])
            lines[s:t] = new + [""]
            squeeze(lines, s + len(new))
            squeeze(lines, s)
        elif e["section"] == "REMOVED":
            s, t = units[e["unit"]]
            del lines[s:t]
            squeeze(lines, s)
        else:
            new = payload(e["fields"]["Text"])
            title = e["fields"]["Section"]
            found = section_matches(lines, title)
            if len(found) > 1:
                raise InputError(f"section '{title}' is ambiguous in {target.name}")
            at = section_end(lines, headings(lines), found[0]) if found else None
            if at is None:
                while lines and not lines[-1].strip():
                    lines.pop()
                lines += ["", "## " + title, ""] if lines else ["## " + title, ""]
                at = len(lines)
            while at > 0 and not lines[at - 1].strip():
                at -= 1
            lines[at:at] = [""] + new + [""]
            squeeze(lines, at + 1 + len(new))
            squeeze(lines, at)
    target.write_text("\n".join(lines).rstrip("\n") + "\n")


def payload(text):
    """A unit's lines from its delta text, without trailing blank lines."""
    lines = text.split("\n")
    while lines and not lines[-1].strip():
        lines.pop()
    return lines


def squeeze(lines, at):
    """Collapse the run of blank lines at an edit boundary, index `at`, to
    one. Blank lines elsewhere, such as inside an untouched unit's fenced
    example, are left as they are."""
    s, e = at, at
    while s > 0 and not lines[s - 1].strip():
        s -= 1
    while e < len(lines) and not lines[e].strip():
        e += 1
    if e - s > 1:
        lines[s:e] = [""]


def held_files(change_dir):
    """The story and scenario files a change holds, as (qualifier, path).
    Files for another feature sit under {feature-id}/ in the change. A
    generated index.md is the directory's OKF listing, not a unit."""
    held = []
    roots = [(change_dir, None)] + [
        (d, d.name)
        for d in sorted(change_dir.iterdir())
        if d.is_dir() and d.name not in ("deltas", "stories", "scenarios")
    ]
    for root, q in roots:
        for sub in ("stories", "scenarios"):
            d = root / sub
            held += [(q, f"{sub}/{f.name}") for f in sorted(d.iterdir()) if f.name != "index.md"] if d.is_dir() else []
    return held


INLINE_LINK = re.compile(r"\]\(\s*<?([^)\s>#?]+)")
LINK_DEFINITION = re.compile(r"^ {0,3}\[[^\]]+\]:\s*<?([^\s>#?]+)", re.M)


def link_targets(text):
    """The targets of inline links and of reference-style link definitions."""
    return INLINE_LINK.findall(text) + LINK_DEFINITION.findall(text)


def dangling_links(feature, trial, deltas, deleted=()):
    """Links in DOCUMENT text that do not resolve in the bundle as it will be
    after canonization. `trial` is the feature in a copy of the features
    directory with the canonization applied. Every relative link counts,
    inline or reference-style, `./` forms included; a link to an existing
    document the change leaves alone resolves. `deleted` holds the real
    paths of app-local files the canonization PR deletes."""
    out = []
    gone = {os.path.realpath(p) for p in deleted}
    for delta, q in deltas:
        for e in parse_delta(delta):
            if e["kind"] != "doc":
                continue
            text = e["fields"].get("Text", e["fields"].get("New text"))
            doc_dir = feature_of(trial, q)
            for link in link_targets(text):
                if re.match(r"^[A-Za-z][A-Za-z0-9+.-]*:|^/", link):
                    continue
                resolved = Path(os.path.normpath(doc_dir / link))
                # A link that leaves the features directory resolves against
                # the real tree, which canonization changes only by its
                # app-local deferrals.
                rel = os.path.relpath(resolved, trial.parent)
                where = resolved if not rel.startswith("..") else Path(os.path.normpath(feature.parent / rel))
                if not where.exists() or os.path.realpath(where) in gone:
                    out.append(
                        f"{prefix(q)}{target_name(delta)}: DOCUMENT links {link}, which does not resolve after canonization; "
                        "reconcile the DOCUMENT text with what shipped"
                    )
    return out


def emptied_bundles(trial, deltas):
    """The other features whose bundles canonization leaves with no spec
    units and no stories or scenarios. `trial` is the change's feature in a
    trial canonization, so the bundles are read as the applied deltas left
    them: a unit moved within a bundle stays, and a rewrite that drops the
    last unit empties it."""
    out = []
    for q in sorted({q for _, q in deltas if q and q != trial.name}):
        fdir = feature_of(trial, q)
        if not fdir.is_dir():
            continue
        files = [
            f for sub in ("stories", "scenarios") for f in (fdir / sub).glob("*")
            if f.is_file() and f.name != "index.md"
        ]
        if not all_unit_ids(fdir) and not files:
            out.append(q)
    return out


def refuse_deletion(feature, change_dir, emptied):
    """Report each bundle canonization would delete while another
    uncanonized change depends on it: a change the bundle holds, or a change
    in any other feature whose feature-qualified deltas target it. Returns
    True when any is found."""
    found = False
    live = [
        d
        for fdir in sorted(p for p in feature.parent.iterdir() if p.is_dir())
        for d in sorted((fdir / "changes").glob("*"))
        if d.is_dir() and d.name != "archive" and d.resolve() != change_dir.resolve()
    ]
    for q in emptied:
        held = [d.name for d in live if d.parent.parent.name == q]
        targeting = [f"{d.parent.parent.name}/{d.name}" for d in live if d.parent.parent.name != q and any((d / "deltas" / q).glob("*.delta.md"))]
        if held:
            print(
                f"{q}: canonizing would delete this bundle, but it holds other changes: {', '.join(held)}; "
                f"canonize them or move them to {feature.name} first, or drop those that have not shipped"
            )
        if targeting:
            print(
                f"{q}: canonizing would delete this bundle, but changes in other features target it: {', '.join(targeting)}; "
                f"canonize them or retarget their deltas to {feature.name} first, or drop those that have not shipped"
            )
        found = found or bool(held or targeting)
    return found


def app_local(deltas):
    """Map each app-local scenario path the deltas list to its entry fields."""
    return {e["unit"]: e["fields"] for delta, _ in deltas for e in parse_delta(delta) if e["kind"] == "app"}


def app_local_plan(change_dir, deltas_dir, repo, promoted):
    """Decide each app-local scenario file the ratified deltas list.

    The promotion PR edited these files in place. A file whose entry the
    reconciled deltas keep without new text shipped as it is. A dropped
    entry defers the file: it goes back to its recorded base text, or is
    deleted when the change added it. An entry with New text (or Text) is a
    partly shipped file, written with that text. Either way the file must
    still read as the promotion PR's merge commit left it; otherwise another
    change has edited it, and the maintainer reconciles it.

    A deferral puts back the recorded base, so that base must be the file as
    it stood just before the promotion PR merged, at the merge commit's first
    parent: absent for an added file. A base recorded before another change
    revised the file would restore a stale version.

    Returns (actions, problems); an action is (path, text or None, note).
    """
    ratified = app_local(delta_files(change_dir))
    reconciled = app_local(delta_files(change_dir, deltas_dir))
    actions, problems = [], []
    for path, fields in ratified.items():
        kept = reconciled.get(path)
        shipped = kept.get("New text", kept.get("Text")) if kept is not None else None
        if kept is not None and shipped is None:
            continue
        if kept is not None:
            actions.append((path, shipped, "keeps only its shipped scenarios"))
        elif "Base text" in fields:
            actions.append((path, fields["Base text"], "restored to its base text"))
        else:
            actions.append((path, None, "removed; the change added it"))
    if actions and not (repo and promoted):
        raise InputError("deferring app-local scenario files needs --repo and --promoted")
    def show(rev, path):
        out = subprocess.run(["git", "-C", str(repo), "show", f"{rev}:{path}"], capture_output=True, text=True)
        return out.stdout if out.returncode == 0 else None

    for path, _, _ in actions:
        current = Path(repo) / path
        merged = show(promoted, path)
        if merged is None or not current.is_file() or normalize(current.read_text()) != normalize(merged):
            problems.append(f"{path}: changed since the promotion PR merged; the maintainer reconciles the deferral")
            continue
        if path in reconciled:
            continue
        before = show(f"{promoted}^1", path)
        base = ratified[path].get("Base text")
        if (before is None) != (base is None) or (base is not None and normalize(before) != normalize(base)):
            problems.append(
                f"{path}: the recorded base text differs from the file before the promotion PR merged; "
                "the maintainer reconciles the deferral"
            )
    return actions, problems


def canonize(feature_dir, change, date, deltas_dir=None, repo=None, promoted=None):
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
    held = held_files(change_dir)
    for key in held:
        if ratified.get(key, ("",))[0] not in ("ADDED", "MODIFIED"):
            print(f"{prefix(key[0])}{key[1]}: the change holds this file, but its deltas do not list it")
            return 1
    writes, deferred = [], []
    for key, (section, text) in reconciled.items():
        if section == "REMOVED":
            continue
        if text is None and key not in held:
            print(f"{prefix(key[0])}{key[1]}: the deltas list this file, but the change does not hold it")
            return 1
        writes.append((key, text))
    deferred = [key for key in held if key not in reconciled]

    # App-local scenario files: the promotion PR edited them in place, so a
    # deferral puts back what was there before the change.
    app_actions, app_problems = app_local_plan(change_dir, deltas_dir, repo, promoted)
    if app_problems:
        print("\n".join(app_problems))
        return 1

    # The rest is checked against a trial canonization in a copy of the
    # features directory, so it reads the bundles as they will be: written
    # documents present, removed and deferred ones gone, emptied bundles
    # deleted, app-local files the deferral deletes included.
    deltas = delta_files(change_dir, deltas_dir)
    with tempfile.TemporaryDirectory() as tmp:
        trial = Path(tmp) / feature.parent.name
        shutil.copytree(feature.parent, trial, symlinks=True)
        apply_canonization(trial / feature.name, change, date, deltas, reconciled, writes, [])
        emptied = emptied_bundles(trial / feature.name, deltas)
        duplicates = duplicate_ids(trial / feature.name, [None] + sorted({q for _, q in deltas if q and q != feature.name}))
        for q in emptied:
            shutil.rmtree(feature_of(trial / feature.name, q))
        deleted = [Path(repo) / path for path, text, _ in app_actions if text is None]
        dangling = dangling_links(feature, trial / feature.name, deltas, deleted)

    # A lineage change that empties another feature's bundle deletes it, so
    # it waits until that bundle holds no other change and no other
    # feature's change targets it.
    if refuse_deletion(feature, change_dir, emptied):
        return 1
    if duplicates or dangling:
        print("\n".join(duplicates + dangling))
        return 1

    archive = apply_canonization(feature, change, date, deltas, reconciled, writes, emptied)
    for path, text, note in app_actions:
        target = Path(repo) / path
        if text is None:
            target.unlink()
        else:
            target.write_text(text.rstrip("\n") + "\n")
        print(f"deferred: {path} {note}")
    for key in deferred:
        print(f"deferred: {prefix(key[0])}{key[1]} stays in {archive.relative_to(feature)}")
    for q in emptied:
        print(f"deleted {q}: no spec units remain")
    print(f"canonized {change} into {feature.name}; archived as {archive.relative_to(feature)}")
    return 0


def apply_canonization(feature, change, date, deltas, reconciled, writes, emptied):
    """Apply checked deltas to FEATURE and archive the change. Returns the
    archive path."""
    change_dir = feature / "changes" / change
    archive = feature / "changes" / "archive" / f"{date}-{change}"
    for delta, q in deltas:
        fdir = feature_of(feature, q)
        apply_delta(fdir / target_name(delta), parse_delta(delta))
    for (q, rel), (section, _) in reconciled.items():
        if section == "REMOVED":
            (feature_of(feature, q) / rel).unlink()
    for (q, rel), text in writes:
        dest = feature_of(feature, q) / rel
        dest.parent.mkdir(parents=True, exist_ok=True)
        if text is None:
            shutil.move(str(change_dir / prefix(q) / rel), str(dest))
        else:
            # A changed, rebased or split file: the reconciled entry carries
            # the text that shipped, and the change's file, as ratified, is
            # archived.
            dest.write_text(text.rstrip("\n") + "\n")
    for d in sorted(change_dir.rglob("*"), reverse=True):
        if d.is_dir() and not any(d.iterdir()):
            d.rmdir()

    archive.parent.mkdir(parents=True, exist_ok=True)
    shutil.move(str(change_dir), str(archive))
    for doc in archive.rglob("*.md"):
        front, body = split_front_matter(doc.read_text(), doc)
        if front:
            doc.write_text(front.replace("\nstatus: stable\n", "\nstatus: deprecated\n") + body)

    # A source bundle left with no spec units and no stories or scenarios is
    # deleted, not left as a stub.
    for q in emptied:
        shutil.rmtree(feature_of(feature, q))
    return archive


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
    p.add_argument("--repo")
    p.add_argument("--promoted")
    args = parser.parse_args(argv)
    try:
        if args.cmd == "overlap":
            return overlap(args.changes)
        if args.cmd == "base-check":
            return base_check(args.feature, args.change, args.deltas)
        if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", args.date):
            raise InputError("--date must be YYYY-MM-DD")
        return canonize(args.feature, args.change, args.date, args.deltas, args.repo, args.promoted)
    except InputError as err:
        print(f"error: {err}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
