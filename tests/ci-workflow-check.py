#!/usr/bin/env python3
"""Checks .github/workflows/tests.yml against docs/development.md.

Usage: ci-workflow-check.py <check> [--workflow PATH] [--doc PATH]

Checks:
  shape   the workflow equals EXPECTED, apart from the suite list and the
          action commit SHAs
  suites  the guard job and the workflow matrix together run exactly the
          suites in the "Running Tests" block of docs/development.md
  pins    every action is pinned to a full commit SHA with a `# v<version>`
          comment

Each check prints one line per problem and exits 1 when it finds any.
tests/ci-workflow.bats runs every check against the real files and against
broken ones.
"""

import argparse
import pathlib
import re
import sys

import yaml

REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent


class CheckFailed(Exception):
    pass


class Loader(yaml.SafeLoader):
    """PyYAML's safe loader, changed to read workflows the way GitHub does.

    Only true and false are booleans, so the `on` key stays a string
    (YAML 1.1 also reads on, off, yes and no as booleans). A duplicate key
    is an error rather than silently replacing the earlier value.
    """

    def construct_mapping(self, node, deep=False):
        seen = set()
        for key_node, _ in node.value:
            key = self.construct_object(key_node, deep=True)
            if key in seen:
                raise yaml.constructor.ConstructorError(
                    None, None, "duplicate key %r" % (key,), key_node.start_mark
                )
            seen.add(key)
        return super().construct_mapping(node, deep)


BOOL = "tag:yaml.org,2002:bool"
Loader.yaml_implicit_resolvers = {
    first: [(tag, regexp) for tag, regexp in resolvers if tag != BOOL]
    for first, resolvers in yaml.SafeLoader.yaml_implicit_resolvers.items()
}
Loader.add_implicit_resolver(BOOL, re.compile(r"^(?:true|True|TRUE|false|False|FALSE)$"), list("tTfF"))


def load_workflow(path):
    with open(path, encoding="utf-8") as handle:
        return yaml.load(handle, Loader=Loader)


def pinned(action):
    """Matches `<action>@<40-hex commit SHA>`."""

    def check(value):
        if not (isinstance(value, str) and re.fullmatch(re.escape(action) + r"@[0-9a-f]{40}", value)):
            return "expected %s@<full commit SHA>, found %r" % (action, value)

    return check


def suite_list(value):
    """Matches a non-empty list of paths. The suites check compares them
    with the docs."""
    if not (isinstance(value, list) and value and all(isinstance(item, str) for item in value)):
        return "expected a list of suite paths, found %r" % (value,)


# The suite that runs these checks. The guard job runs it on its own.
GUARD_SUITE = "tests/ci-workflow.bats"
GUARD_RUN = "nix develop -c bats " + GUARD_SUITE


def suite_steps(run_step):
    """The steps every suite job runs: checkout, Nix, then `run_step`."""
    return [
        {"uses": pinned("actions/checkout"), "with": {"persist-credentials": False}},
        {
            "uses": pinned("cachix/install-nix-action"),
            "with": {"github_access_token": "${{ secrets.GITHUB_TOKEN }}"},
        },
        run_step,
    ]


# The one supported workflow. Every key and value must match exactly,
# except the two placeholders: the matrix suite list (checked by `suites`)
# and the action commit SHAs (checked by `pins`). To change anything else
# in the workflow, change it here too, deliberately: these settings make
# every pull request and every push to main run every suite, and make a
# failing suite fail CI.
EXPECTED = {
    "name": "Tests",
    # No filters or types: every pull request, whatever its base branch.
    "on": {"pull_request": None, "push": {"branches": ["main"]}},
    "permissions": {"contents": "read"},
    # Runs for one pull request share a group and cancel superseded runs.
    # Each push to main gets its own group, so no push run is canceled.
    "concurrency": {
        "group": "${{ github.workflow }}-${{ github.event_name == 'pull_request' && github.ref || github.run_id }}",
        "cancel-in-progress": "${{ github.event_name == 'pull_request' }}",
    },
    "jobs": {
        # Runs the guard suite outside the matrix, so editing the matrix
        # cannot drop it.
        "guard": {
            "name": "bats " + GUARD_SUITE,
            "runs-on": "ubuntu-latest",
            "steps": suite_steps({"name": "Run suite", "run": GUARD_RUN}),
        },
        "bats": {
            "name": "bats ${{ matrix.suite }}",
            "runs-on": "ubuntu-latest",
            "strategy": {"fail-fast": False, "matrix": {"suite": suite_list}},
            "steps": suite_steps(
                {
                    "name": "Run suite",
                    "env": {"SUITE": "${{ matrix.suite }}"},
                    "run": 'nix develop -c bats "$SUITE"',
                }
            ),
        },
    },
}


def differences(expected, actual, path=""):
    """Yields one line per place where `actual` differs from `expected`."""
    if callable(expected):
        problem = expected(actual)
        if problem:
            yield "%s: %s" % (path, problem)
    elif isinstance(expected, dict):
        if not isinstance(actual, dict):
            yield "%s: expected a mapping, found %r" % (path or "workflow", actual)
            return
        def child(key):
            name = key if isinstance(key, str) else repr(key)
            return "%s.%s" % (path, name) if path else name

        for key in expected:
            if key in actual:
                yield from differences(expected[key], actual[key], child(key))
            else:
                yield "%s: missing" % child(key)
        for key in actual:
            if key not in expected:
                yield "%s: unexpected key" % child(key)
    elif isinstance(expected, list):
        if not isinstance(actual, list) or len(actual) != len(expected):
            yield "%s: expected %d items, found %r" % (path, len(expected), actual)
            return
        for index, (want, have) in enumerate(zip(expected, actual)):
            yield from differences(want, have, "%s[%d]" % (path, index))
    elif type(actual) is not type(expected) or actual != expected:
        yield "%s: expected %r, found %r" % (path, expected, actual)


def check_shape(workflow, args):
    problems = list(differences(EXPECTED, workflow))
    if problems:
        problems.append(
            "the workflow must match EXPECTED in tests/ci-workflow-check.py; "
            "to change the workflow, update EXPECTED deliberately"
        )
    return problems


# Commands allowed in the "Running Tests" block that are not bats suites.
NON_SUITE_COMMANDS = {"git diff --check"}

SUITE_COMMAND = re.compile(r"nix develop -c bats (\S+)")
FENCE = re.compile(r" {0,3}(`{3,}|~{3,})(.*)")


def documented_suites(doc_path):
    """Returns the suite paths in the "Running Tests" block, in order.

    The section runs from "## Running Tests" to the next level-1 or level-2
    heading outside a code block, and must hold exactly one fenced code
    block. A fence is three or more backticks or tildes; it closes only on
    a line of the same character, at least as long, with nothing after it.
    Every command in the block must be a `nix develop -c bats <path>` line
    or one of NON_SUITE_COMMANDS.
    """
    lines = pathlib.Path(doc_path).read_text(encoding="utf-8").splitlines()
    try:
        start = next(i for i, line in enumerate(lines) if line.strip() == "## Running Tests")
    except StopIteration:
        raise CheckFailed("%s has no '## Running Tests' section" % doc_path)

    blocks, block, fence = [], None, None
    for line in lines[start + 1 :]:
        if block is None:
            if re.match(r"#{1,2}\s", line):
                break
            match = FENCE.fullmatch(line)
            # A backtick fence's info string cannot hold a backtick.
            if match and not (match.group(1)[0] == "`" and "`" in match.group(2)):
                block, fence = [], match.group(1)
        elif re.fullmatch(r" {0,3}%s{%d,}\s*" % (re.escape(fence[0]), len(fence)), line):
            blocks.append(block)
            block = None
        else:
            block.append(line)
    if block is not None:
        raise CheckFailed("Running Tests has an unclosed code fence")
    if len(blocks) != 1:
        raise CheckFailed("Running Tests must hold exactly one code block, found %d" % len(blocks))

    suites, problems = [], []
    for raw in blocks[0]:
        command = raw.strip()
        if not command or command.startswith("#"):
            continue
        match = SUITE_COMMAND.fullmatch(command)
        if match:
            suites.append(match.group(1))
        elif command not in NON_SUITE_COMMANDS:
            problems.append(
                "unrecognized command in Running Tests: %r (list a suite as "
                "'nix develop -c bats <path>', or add the command to "
                "NON_SUITE_COMMANDS in tests/ci-workflow-check.py)" % command
            )
    if problems:
        raise CheckFailed("\n".join(problems))
    if not suites:
        raise CheckFailed("Running Tests lists no suites")
    return suites


def duplicates(items):
    return sorted({item for item in items if items.count(item) > 1})


def guard_suites(workflow):
    """Returns [GUARD_SUITE] when the guard job's last step runs it, else []."""
    try:
        run = workflow["jobs"]["guard"]["steps"][-1]["run"]
    except (KeyError, IndexError, TypeError):
        return []
    return [GUARD_SUITE] if run == GUARD_RUN else []


def check_suites(workflow, args):
    """Compares the documented suites with the suites CI runs: the guard
    job's suite plus the matrix."""
    documented = documented_suites(args.doc)
    try:
        matrix = workflow["jobs"]["bats"]["strategy"]["matrix"]["suite"]
    except (KeyError, TypeError):
        raise CheckFailed("workflow has no jobs.bats.strategy.matrix.suite list")
    problem = suite_list(matrix)
    if problem:
        raise CheckFailed("jobs.bats.strategy.matrix.suite: " + problem)
    ci = guard_suites(workflow) + matrix

    problems = []
    for suite in duplicates(documented):
        problems.append("listed twice in docs: %s" % suite)
    for suite in duplicates(ci):
        problems.append("run twice by the workflow: %s" % suite)
    for suite in documented:
        if suite not in ci:
            problems.append("in docs but not run by the workflow: %s" % suite)
    for suite in ci:
        if suite not in documented:
            problems.append("run by the workflow but not in docs: %s" % suite)
    for suite in dict.fromkeys(documented + ci):
        problem = suite_path_problem(suite)
        if problem:
            problems.append("%s: %s" % (problem, suite))
    return problems


def suite_path_problem(suite):
    """Returns why `suite` is not a valid suite path, or None.

    A suite is a repository-relative path to a `.bats` file, or to a
    directory with a `.bats` file directly inside it (bats runs only those,
    not subdirectories). A leading `-` would reach bats as an option.
    """
    if suite.startswith("-"):
        return "suite path starts with '-'"
    path = pathlib.PurePosixPath(suite)
    if path.is_absolute() or ".." in path.parts:
        return "suite path is not repository-relative"
    full = REPO_ROOT / path
    if full.is_file() and full.suffix == ".bats":
        return None
    if full.is_dir() and any(full.glob("*.bats")):
        return None
    return "not a .bats file or a directory holding .bats files"


PINNED_ACTION = re.compile(r"[\w.-]+/[\w./-]+@[0-9a-f]{40}")
VERSION_COMMENT = re.compile(r"(?:^|\s)#\s*v\d")


def uses_nodes(node):
    """Yields the value node of every `uses` key in a composed YAML tree,
    so flow-style steps and quoted keys count."""
    if isinstance(node, yaml.MappingNode):
        for key, value in node.value:
            if isinstance(key, yaml.ScalarNode) and key.value == "uses":
                yield value
            else:
                yield from uses_nodes(value)
    elif isinstance(node, yaml.SequenceNode):
        for item in node.value:
            yield from uses_nodes(item)


def check_pins(workflow, args):
    """Checks that each action is pinned to a full commit SHA, with the
    release tag in a `# v<version>` comment after it on the same line.

    Comments are not part of the YAML data, so each reference's node gives
    its source line and the comment is read from the rest of that line.
    Local actions (`uses: ./path`) are skipped.
    """
    text = pathlib.Path(args.workflow).read_text(encoding="utf-8")
    lines = text.splitlines()
    nodes = list(uses_nodes(yaml.compose(text, Loader=Loader)))
    if not nodes:
        return ["no action references (uses) found"]
    problems = []
    for node in nodes:
        reference = node.value
        if isinstance(reference, str) and reference.startswith("./"):
            continue
        if not isinstance(reference, str) or not PINNED_ACTION.fullmatch(reference):
            problems.append("not pinned to a full commit SHA: %s" % reference)
            continue
        end = node.end_mark
        if end.line != node.start_mark.line or not VERSION_COMMENT.search(lines[end.line][end.column :]):
            problems.append("line %d: no '# v<version>' comment after %s" % (end.line + 1, reference))
    return problems


CHECKS = {
    "pins": check_pins,
    "shape": check_shape,
    "suites": check_suites,
}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("check", choices=sorted(CHECKS))
    parser.add_argument("--workflow", default=REPO_ROOT / ".github/workflows/tests.yml")
    parser.add_argument("--doc", default=REPO_ROOT / "docs/development.md")
    args = parser.parse_args()

    try:
        problems = CHECKS[args.check](load_workflow(args.workflow), args)
    except CheckFailed as failure:
        problems = [str(failure)]
    except yaml.YAMLError as error:
        problems = ["cannot parse %s: %s" % (args.workflow, error)]
    for problem in problems:
        print(problem)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
