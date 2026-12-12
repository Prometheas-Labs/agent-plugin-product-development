#!/usr/bin/env python3
"""Check that code links only to features that exist.

Usage:
    feature-tags.py check SOURCE_ROOT... [--exclude DIR]... [--product BUNDLE]

Run it from the project root. It scans each SOURCE_ROOT for `@feature
<feature-id>` tags in documentation comments and for files under a
`features/<feature-id>/` directory inside that root, and reports every tag or
path whose feature has no directory under BUNDLE/features/. BUNDLE defaults
to docs/product.

It skips docs/product, BUNDLE, every directory whose name starts with a dot,
and each directory named by --exclude. The rules apply to each SOURCE_ROOT
and the directories above it as well as to the directories inside it, so a
root inside a skipped directory is skipped whole, with a note on stderr. An
exclusion is a directory path relative to the working directory; shell
wildcards (`*`, `?`, `[...]`) match within one path segment, so
`packages/*/test/fixtures` skips the fixtures of every package.

Recognized tag forms, by file:
    /** ... */          .js .jsx .mjs .cjs .ts .tsx .mts .cts .java .kt .kts
                        .swift .scala .groovy .c .h .cc .cpp .cxx .hpp .hh
                        .m .mm .cs .go .php .dart .rs
    /// and //!         .rs .swift
    docstrings          .py .pyi (module, class and function docstrings)
    # comments          .sh .bash .zsh .ksh, other files (not Markdown) with
                        a sh, bash, zsh, ksh or dash shebang, and .yml
                        .yaml; on their own line or after code, outside
                        quotes

A tag anywhere else is ignored: in a string literal, a YAML block scalar, a
shell heredoc, an ordinary comment, or a file of any other kind, Markdown
included. The path convention applies to every file the scan reaches.

Exit status:
    0  every tag and path names an existing feature
    1  a tag or path names a missing feature, a tag has no valid feature ID,
       a source file could not be read, or a Python file could not be
       parsed; binary files are skipped without a problem
    2  usage problem

The script needs Python 3.9 or later and nothing outside the standard library.
"""

from __future__ import annotations

import argparse
import ast
import bisect
import fnmatch
import os
import re
import sys
from pathlib import Path

DEFAULT_PRODUCT = "docs/product"
FEATURE_ID = re.compile(r"[a-z0-9]+(?:-[a-z0-9]+)*")
TAG = re.compile(r"(?<![\w@.-])@feature(?![\w-])[ \t]*([^\s]*)")

BLOCK_DOC = {
    "js", "jsx", "mjs", "cjs", "ts", "tsx", "mts", "cts", "java", "kt", "kts",
    "swift", "scala", "groovy", "c", "h", "cc", "cpp", "cxx", "hpp", "hh",
    "m", "mm", "cs", "go", "php", "dart", "rs",
}
LINE_DOC = {"rs", "swift"}
# Languages whose backtick literals are strings that may span lines.
BACKTICK = {"js", "jsx", "mjs", "cjs", "ts", "tsx", "mts", "cts", "go"}
# Languages with """ multi-line strings.
TRIPLE_QUOTE = {"java", "kt", "kts", "swift", "scala", "groovy", "dart"}
PYTHON = {"py", "pyi"}
SHELL = {"sh", "bash", "zsh", "ksh"}
YAML = {"yml", "yaml"}
MARKDOWN = {"md", "markdown"}
RUST_CHAR = re.compile(r"'(?:\\(?:u\{[0-9a-fA-F]{1,6}\}|x[0-9a-fA-F]{2}|.)|[^'\\\n])'")
SHEBANG = re.compile(r"^#!\S*(?:/|\benv\s+)(?:sh|bash|zsh|ksh|dash)\b")

# A Rust raw string opens with r, br or cr, any number of #, and a quote.
RUST_RAW = re.compile(r'[bc]?r(#*)"')
BLOCK_MARK = re.compile(r"/\*|\*/")
# Group 1 is the indentation and any `- ` entry markers; group 2 the key.
# Anchors (`&name`) and tags (`!tag`) may precede the `|` or `>` indicator.
BLOCK_SCALAR = re.compile(
    r"""^(\s*(?:-\s+)*)((?:"[^"]*"|'[^']*'|[^\s#'"][^#]*?)\s*:\s+)?(?:[!&]\S*\s+)*"""
    r"""[|>][-+1-9]{0,2}\s*(?:\#.*)?$"""
)
# What may precede a YAML quote that opens a quoted scalar: the line start,
# or a `:`, `-`, `?`, `[`, `{` or `,` indicator, then any tags or anchors.
YAML_QUOTE_CONTEXT = re.compile(r"(?:^|[:\-?\[{,])(?:\s+[!&]\S*)*\s*$")
# Characters that end a word in shell, so a `#` after them opens a comment.
SHELL_WORD_END = " \t;&|()"
SHELL_DELIMITER_END = " \t;&|<>()"


def plural(count: int, word: str) -> str:
    return f"{count} {word}" if count == 1 else f"{count} {word}s"


def posix(path: str) -> str:
    return path.replace(os.sep, "/")


def display(path: str) -> str:
    return posix(os.path.relpath(path))


class Source:
    """A file's text with offsets mapped to line numbers."""

    def __init__(self, text: str):
        self.text = text
        self.starts = [0] + [m.end() for m in re.finditer("\n", text)]

    def line(self, offset: int) -> int:
        return bisect.bisect_right(self.starts, offset)


def block_comment_end(text: str, start: int, nested: bool) -> int:
    """The offset of the `*/` that closes a block comment whose body starts
    at start, or -1 when none does. Where comments nest, as in Rust, each
    inner `/*` needs its own `*/`; elsewhere the first `*/` closes it."""
    if not nested:
        return text.find("*/", start)
    depth = 1
    for mark in BLOCK_MARK.finditer(text, start):
        depth += 1 if mark.group() == "/*" else -1
        if depth == 0:
            return mark.start()
    return -1


def c_doc_comments(src: Source, ext: str):
    """Yields (offset, content) for each doc comment in C-family source.

    Strings are skipped so that comment markers inside them don't count. A
    single- or double-quoted string ends at a newline even when unclosed,
    which keeps a stray quote from hiding the rest of the file. Rust's
    strings, raw strings included, span lines, as do backtick and triple-
    quoted strings where the language has them. Rust block comments nest.
    """
    text = src.text
    n = len(text)
    line_doc = ext in LINE_DOC
    backtick = ext in BACKTICK
    triple = ext in TRIPLE_QUOTE
    rust = ext == "rs"
    i = 0
    while i < n:
        c = text[i]
        if rust and c in "bcr" and (i == 0 or not (text[i - 1].isalnum() or text[i - 1] == "_")):
            raw = RUST_RAW.match(text, i)
            if raw:
                close = '"' + raw.group(1)
                end = text.find(close, raw.end())
                i = n if end < 0 else end + len(close)
                continue
        if c == "/" and text.startswith("//", i):
            end = text.find("\n", i)
            end = n if end < 0 else end
            if line_doc and (
                (text.startswith("///", i) and not text.startswith("////", i))
                or text.startswith("//!", i)
            ):
                yield i + 3, text[i + 3:end]
            i = end
        elif c == "/" and text.startswith("/*", i):
            end = block_comment_end(text, i + 2, rust)
            end = n if end < 0 else end
            if text.startswith("/**", i) and not text.startswith("/**/", i):
                yield i + 3, text[i + 3:end]
            i = end + 2
        elif triple and text.startswith('"""', i):
            end = text.find('"""', i + 3)
            i = n if end < 0 else end + 3
        elif rust and c == "'":
            # A Rust char literal, or else a lifetime such as 'a.
            char = RUST_CHAR.match(text, i)
            i = char.end() if char else i + 1
        elif c in "\"'" or (backtick and c == "`"):
            multiline = c == "`" or (rust and c == '"')
            # A Go backtick string is raw: a backslash escapes nothing.
            escapes = not (c == "`" and ext == "go")
            i += 1
            while i < n and text[i] != c and (multiline or text[i] != "\n"):
                i += 2 if escapes and text[i] == "\\" else 1
            i += 1
        else:
            i += 1


def python_docstrings(src: Source, path: str, problems: list[str]):
    """Yields (offset, content) for each module, class and function docstring."""
    try:
        tree = ast.parse(src.text, filename=path)
    except (SyntaxError, ValueError) as exc:
        line = getattr(exc, "lineno", None) or 1
        problems.append(
            f"{display(path)}:{line}: cannot parse Python ({exc.__class__.__name__}); "
            "fix it, or exclude its directory if it is not source"
        )
        return
    kinds = (ast.Module, ast.ClassDef, ast.FunctionDef, ast.AsyncFunctionDef)
    for node in ast.walk(tree):
        if not isinstance(node, kinds) or not node.body:
            continue
        first = node.body[0]
        if not (isinstance(first, ast.Expr) and isinstance(first.value, ast.Constant)
                and isinstance(first.value.value, str)):
            continue
        offset = src.starts[first.value.lineno - 1]
        segment = src.text[offset:]
        # Locate the literal from its line; col_offset counts UTF-8 bytes.
        line_bytes = segment.split("\n", 1)[0].encode("utf-8")
        start = offset + len(line_bytes[:first.value.col_offset].decode("utf-8", "replace"))
        literal = ast.get_source_segment(src.text, first.value) or ""
        quote_at = min((literal.find(q) for q in ('"', "'") if q in literal), default=0)
        quote = literal[quote_at:quote_at + 3]
        if quote not in ('"""', "'''"):
            quote = literal[quote_at:quote_at + 1]
        body_start = quote_at + len(quote)
        yield start + body_start, literal[body_start:len(literal) - len(quote)]


def heredoc_delimiter(line: str, i: int) -> tuple[tuple[str, bool] | None, int]:
    """Reads the heredoc operator at line[i] (`<<`, or `<<-`, which strips
    leading tabs) and its delimiter word. Returns ((delimiter, strip_tabs),
    end), with the word's quotes and backslashes removed, or (None, i + 2)
    when no word follows."""
    n = len(line)
    j = i + 2
    strip_tabs = j < n and line[j] == "-"
    j += strip_tabs
    while j < n and line[j] in " \t":
        j += 1
    word = []
    while j < n and line[j] not in SHELL_DELIMITER_END:
        c = line[j]
        if c in "'\"":
            end = line.find(c, j + 1)
            end = n if end < 0 else end
            word.append(line[j + 1:end])
            j = end + 1
        elif c == "\\" and j + 1 < n:
            word.append(line[j + 1])
            j += 2
        else:
            word.append(c)
            j += 1
    # Any word is a delimiter once quotes are removed, `<<1EOF` included.
    delimiter = "".join(word)
    if not delimiter:
        return None, i + 2
    return (delimiter, strip_tabs), j


def block_scalar_indent(line: str) -> int | None:
    """The indentation a YAML block scalar opened on line must exceed, or
    None when the line opens none. With a key it is the key's column; under
    a bare `- ` entry it is the column of that `-`."""
    match = BLOCK_SCALAR.match(line)
    if not match:
        return None
    prefix = match.group(1)
    if match.group(2) or "-" not in prefix:
        return len(prefix)
    return prefix.rindex("-")


def hash_comments(src: Source, yaml_file: bool):
    """Yields (offset, content) for each `#` comment in shell or YAML.

    A `#` opens a comment at the start of a line or after whitespace, and in
    shell also after `;`, `&`, `|`, `(` or `)`, unless it is inside quotes.
    Quoted strings may span lines; in a YAML flow collection a quote may
    also follow `:` directly. Lines inside a YAML block scalar or a shell
    heredoc are string content and are skipped.
    """
    shell = not yaml_file
    quote = None  # the open quote, carried across lines: ', " or $'
    flow = 0  # YAML flow collection depth, carried across lines
    block_indent = None  # YAML block scalar: content is indented past this
    pending: list[tuple[str, bool]] = []  # heredocs whose bodies follow this line
    heredocs: list[tuple[str, bool]] = []  # heredoc bodies being read
    for number, line in enumerate(src.text.split("\n")):
        offset = src.starts[number]
        if heredocs:
            delimiter, strip_tabs = heredocs[0]
            if (line.lstrip("\t") if strip_tabs else line) == delimiter:
                heredocs.pop(0)
            continue
        if block_indent is not None:
            if not line.strip() or len(line) - len(line.lstrip(" ")) > block_indent:
                continue
            block_indent = None
        if number == 0 and shell and line.startswith("#!"):
            continue
        started_quoted = quote is not None
        n = len(line)
        i = 0
        while i < n:
            c = line[i]
            if quote is not None:
                if c == "\\" and quote != "'":
                    i += 2
                    continue
                if quote == "'" and yaml_file and line.startswith("''", i):
                    i += 2
                    continue
                if c == quote[-1]:
                    quote = None
                i += 1
                continue
            if c == "#" and (i == 0 or line[i - 1] in (SHELL_WORD_END if shell else " \t")):
                yield offset + i + 1, line[i + 1:]
                break
            if shell:
                if c == "\\":
                    i += 2
                    continue
                if c == "'":
                    quote = "$'" if i > 0 and line[i - 1] == "$" else "'"
                elif c == '"':
                    quote = '"'
                elif line.startswith("<<<", i):
                    i += 3  # a here-string, not a heredoc
                    continue
                elif (line.startswith("<<", i)
                      and line.count("((", 0, i) <= line.count("))", 0, i)):
                    heredoc, i = heredoc_delimiter(line, i)
                    if heredoc:
                        pending.append(heredoc)
                    continue
            elif c in "'\"" and (i == 0 or line[i - 1] in " \t[{,"
                                 or (flow and line[i - 1] == ":")) \
                    and YAML_QUOTE_CONTEXT.search(line, 0, i):
                quote = c
            elif c in "[{" and (i == 0 or line[i - 1] in " \t"
                                or (flow and line[i - 1] in "[{,:")) \
                    and YAML_QUOTE_CONTEXT.search(line, 0, i):
                flow += 1
            elif c in "]}" and flow:
                flow -= 1
            i += 1
        if quote is not None:
            continue
        if pending:
            heredocs, pending = pending, []
        elif yaml_file and not started_quoted:
            block_indent = block_scalar_indent(line)


def comment_kind(path: str, head: str) -> str | None:
    ext = os.path.splitext(path)[1][1:].lower()
    if ext in BLOCK_DOC:
        return "c"
    if ext in PYTHON:
        return "python"
    if ext in SHELL:
        return "shell"
    if ext in YAML:
        return "yaml"
    # Any other file is a shell script when its shebang says so, whether or
    # not it has an extension; Markdown is never scanned.
    if ext not in MARKDOWN and SHEBANG.match(head):
        return "shell"
    return None


def read_text(path: str) -> str | None:
    """The file's text, or None when it is binary. Raises OSError when the
    file cannot be read."""
    with open(path, "rb") as handle:
        data = handle.read()
    if b"\0" in data[:8192]:
        return None
    return data.decode("utf-8", "replace")


class Check:
    def __init__(self, product: str):
        self.product = product
        self.features_dir = os.path.join(product, "features")
        self.problems: list[str] = []
        self.tags = 0
        self.paths = 0
        self.mapped: set[str] = set()  # real paths counted as mapped
        self.pairs: set[tuple[str, str]] = set()  # (real path, feature ID) checked
        self.scanned: set[str] = set()  # real paths whose comments were read

    def missing(self, feature_id: str) -> str | None:
        if os.path.isdir(os.path.join(self.features_dir, feature_id)):
            return None
        return f"{display(self.features_dir)}/{feature_id}/ does not exist"

    def scan_file(self, path: str, root: str) -> None:
        """Checks the file's path against root, and its tags once however
        many roots reach it."""
        rel = display(path)
        real = os.path.realpath(path)
        # The features/<feature-id>/ pair counts only inside the source root,
        # so overlapping roots each check it.
        parts = posix(os.path.relpath(path, root)).split("/")
        for i in range(len(parts) - 2):
            if parts[i] != "features":
                continue
            feature_id = parts[i + 1]
            if real not in self.mapped:
                self.mapped.add(real)
                self.paths += 1
            if (real, feature_id) in self.pairs:
                continue
            self.pairs.add((real, feature_id))
            problem = self.missing(feature_id)
            if problem:
                self.problems.append(f"{rel}: path names features/{feature_id}/, but {problem}")

        if real in self.scanned:
            return
        self.scanned.add(real)
        try:
            text = read_text(path)
        except OSError as exc:
            self.problems.append(
                f"{rel}: cannot read ({exc.strerror or exc.__class__.__name__}); "
                "fix its permissions, or exclude its directory if it is not source")
            return
        if text is None:
            return
        kind = comment_kind(path, text[:200])
        if kind is None:
            return
        src = Source(text)
        if kind == "c":
            ext = os.path.splitext(path)[1][1:].lower()
            comments = c_doc_comments(src, ext)
        elif kind == "python":
            comments = python_docstrings(src, path, self.problems)
        else:
            comments = hash_comments(src, kind == "yaml")
        for offset, content in comments:
            for match in TAG.finditer(content):
                self.tags += 1
                line = src.line(offset + match.start())
                feature_id = match.group(1)
                where = f"{rel}:{line}: @feature"
                if not feature_id:
                    self.problems.append(f"{where} with no feature ID")
                elif not FEATURE_ID.fullmatch(feature_id):
                    self.problems.append(
                        f"{where} {feature_id}: not a feature ID (lowercase kebab-case)")
                else:
                    problem = self.missing(feature_id)
                    if problem:
                        self.problems.append(f"{where} {feature_id}: {problem}")


def exclusion_matches(pattern: list[str], rel: str) -> bool:
    parts = rel.split("/")
    return len(parts) == len(pattern) and all(
        fnmatch.fnmatchcase(part, glob) for part, glob in zip(parts, pattern))


def normalize(path: str) -> str:
    return posix(os.path.normpath(os.path.relpath(path) if os.path.isabs(path) else path))


def run_check(roots: list[str], exclusions: list[str], product: str) -> int:
    for root in roots:
        if not os.path.isdir(root):
            print(f"feature-tags.py: source root {root} is not a directory", file=sys.stderr)
            return 2
    if not os.path.isdir(product):
        print(f"feature-tags.py: {product} is not a directory; pass the bundle with --product",
              file=sys.stderr)
        return 2

    patterns = {exclusion: normalize(exclusion).split("/") for exclusion in exclusions}
    used: set[str] = set()
    # docs/product/ is always protected, as well as any other bundle named.
    bundles = {os.path.realpath(DEFAULT_PRODUCT): DEFAULT_PRODUCT,
               os.path.realpath(product): normalize(product)}

    def skip_reason(directory: str) -> str | None:
        """Why the scan skips directory, or None when it doesn't."""
        name = os.path.basename(os.path.normpath(directory))
        if name.startswith(".") and name not in (".", ".."):
            return f"{normalize(directory)} is a dot-directory"
        bundle = bundles.get(os.path.realpath(directory))
        if bundle is not None:
            return f"{bundle} is a product bundle"
        rel = normalize(directory)
        for exclusion, pattern in patterns.items():
            if exclusion_matches(pattern, rel):
                used.add(exclusion)
                return f"{exclusion} is excluded"
        return None

    def root_skip_reason(root: str) -> str | None:
        """Applies the skip rules to the root and every directory above it,
        up to the working directory."""
        parts = normalize(root).split("/")
        if parts[0] != "..":
            # The working directory is an ancestor of every root inside it.
            reason = skip_reason(".")
            if reason:
                return reason
        for depth in range(1, len(parts) + 1):
            if parts[depth - 1] in (".", ".."):
                continue
            reason = skip_reason("/".join(parts[:depth]))
            if reason:
                return reason
        return None

    check = Check(product)
    for root in roots:
        reason = root_skip_reason(root)
        if reason:
            print(f"feature-tags.py: source root {normalize(root)} is skipped: {reason}",
                  file=sys.stderr)
            continue
        def walk_error(error: OSError) -> None:
            check.problems.append(f"{normalize(error.filename or root)}: cannot read directory ({error.strerror})")

        for directory, dirnames, filenames in os.walk(root, onerror=walk_error):
            dirnames[:] = sorted(
                name for name in dirnames
                if not skip_reason(os.path.join(directory, name)))
            for name in sorted(filenames):
                path = os.path.join(directory, name)
                if os.path.isfile(path):
                    check.scan_file(path, root)

    for exclusion in exclusions:
        if exclusion not in used:
            print(f"feature-tags.py: warning: --exclude {exclusion} matched no directory",
                  file=sys.stderr)

    counts = f"{plural(check.tags, 'tag')} and {plural(check.paths, 'path')}"
    if check.problems:
        for problem in check.problems:
            print(problem)
        print(f"{plural(len(check.problems), 'feature-tag problem')} ({counts} checked)")
        return 1
    print(f"feature tags passed: {counts} name existing features")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Check @feature tags and features/<feature-id>/ paths against docs/product/features/.")
    commands = parser.add_subparsers(dest="command", required=True)
    check_cmd = commands.add_parser("check", help="report tags and paths that name a missing feature")
    check_cmd.add_argument("roots", nargs="+", metavar="SOURCE_ROOT")
    check_cmd.add_argument("--exclude", action="append", default=[], metavar="DIR",
                           help="skip this directory; wildcards match within one path segment")
    check_cmd.add_argument("--product", default=DEFAULT_PRODUCT, metavar="BUNDLE",
                           help="the product bundle (default: docs/product)")
    args = parser.parse_args(argv)
    return run_check(args.roots, args.exclude, args.product)


if __name__ == "__main__":
    sys.exit(main())
