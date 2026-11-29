#!/usr/bin/env python3
"""Checks .github/workflows/tests.yml against docs/development.md.

Usage: ci-workflow-check.py <check> [--workflow PATH] [--doc PATH]

Each check prints one line per problem and exits 1 when it finds any.
A check function takes the parsed workflow and the parsed arguments.
tests/ci-workflow.bats runs every check against the real files and
against broken copies.
"""

import argparse
import pathlib
import re
import sys

import yaml

REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent

# Commands allowed in the "Running Tests" block that are not bats suites.
NON_SUITE_COMMANDS = {"git diff --check"}

SUITE_COMMAND = re.compile(r"nix develop -c bats (\S+)")


class CheckFailed(Exception):
    pass


def load_workflow(path):
    with open(path, encoding="utf-8") as handle:
        return yaml.safe_load(handle)


def suite_jobs(workflow):
    """Returns (name, job) for each job with a `suite` matrix."""
    jobs = [
        (name, job)
        for name, job in (workflow.get("jobs") or {}).items()
        if "suite" in ((job.get("strategy") or {}).get("matrix") or {})
    ]
    if not jobs:
        raise CheckFailed("no job has a strategy.matrix.suite list")
    return jobs


def documented_suites(doc_path):
    """Returns the suite paths in the "Running Tests" block, in order.

    The section runs from "## Running Tests" to the next level-2 heading
    and must hold exactly one fenced block. Every command in it must be a
    `nix develop -c bats <path>` line or one of NON_SUITE_COMMANDS.
    """
    lines = pathlib.Path(doc_path).read_text(encoding="utf-8").splitlines()
    try:
        start = next(i for i, line in enumerate(lines) if line.strip() == "## Running Tests")
    except StopIteration:
        raise CheckFailed("%s has no '## Running Tests' section" % doc_path)

    section = []
    for line in lines[start + 1 :]:
        if re.match(r"##\s", line):
            break
        section.append(line)

    blocks, block = [], None
    for line in section:
        if line.strip().startswith("```"):
            if block is None:
                block = []
            else:
                blocks.append(block)
                block = None
        elif block is not None:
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


def check_suites(workflow, args):
    documented = documented_suites(args.doc)
    matrix = []
    for name, job in suite_jobs(workflow):
        suites = job["strategy"]["matrix"]["suite"]
        if not isinstance(suites, list) or not all(isinstance(s, str) for s in suites):
            raise CheckFailed("job %s: matrix.suite must be a list of paths" % name)
        matrix.extend(suites)

    problems = []
    for suite in duplicates(documented):
        problems.append("listed twice in docs: %s" % suite)
    for suite in duplicates(matrix):
        problems.append("listed twice in the workflow matrix: %s" % suite)
    for suite in documented:
        if suite not in matrix:
            problems.append("in docs but not in the workflow matrix: %s" % suite)
        if not (REPO_ROOT / suite).exists():
            problems.append("documented suite does not exist: %s" % suite)
    for suite in matrix:
        if suite not in documented:
            problems.append("in the workflow matrix but not in docs: %s" % suite)
    return problems


CHECKS = {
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
    for problem in problems:
        print(problem)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
