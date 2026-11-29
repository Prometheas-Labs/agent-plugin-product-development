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


# A minimal evaluator for GitHub Actions expressions: string literals,
# true/false/null, dotted context names, !, ==, !=, && and ||, and
# parentheses. Enough to evaluate the concurrency settings.
EXPRESSION_TOKEN = re.compile(r"\s*(?:(==|!=|&&|\|\||!|\(|\))|'((?:[^']|'')*)'|([A-Za-z_][\w.-]*))")


def evaluate(expression, context):
    tokens, position = [], 0
    expression = expression.strip()
    while position < len(expression):
        match = EXPRESSION_TOKEN.match(expression, position)
        if not match or match.end() == position:
            raise CheckFailed("cannot parse expression: %r" % expression)
        operator, string, name = match.groups()
        if operator:
            tokens.append(("op", operator))
        elif string is not None:
            tokens.append(("value", string.replace("''", "'")))
        else:
            literals = {"true": True, "false": False, "null": None}
            if name in literals:
                tokens.append(("value", literals[name]))
            else:
                value = context
                for part in name.split("."):
                    value = value.get(part) if isinstance(value, dict) else None
                tokens.append(("value", value))
        position = match.end()

    def peek():
        return tokens[0] if tokens else (None, None)

    def take(operator):
        if peek() == ("op", operator):
            tokens.pop(0)
            return True
        return False

    def parse_or():
        left = parse_and()
        while take("||"):
            right = parse_and()
            left = left if left else right
        return left

    def parse_and():
        left = parse_equality()
        while take("&&"):
            right = parse_equality()
            left = right if left else left
        return left

    def parse_equality():
        left = parse_unary()
        if take("=="):
            return left == parse_unary()
        if take("!="):
            return left != parse_unary()
        return left

    def parse_unary():
        if take("!"):
            return not parse_unary()
        if take("("):
            value = parse_or()
            if not take(")"):
                raise CheckFailed("unbalanced parentheses: %r" % expression)
            return value
        kind, value = tokens.pop(0) if tokens else (None, None)
        if kind != "value":
            raise CheckFailed("unexpected token in expression: %r" % expression)
        return value

    value = parse_or()
    if tokens:
        raise CheckFailed("trailing tokens in expression: %r" % expression)
    return value


def render(value, context):
    """Evaluates a workflow value that may hold ${{ }} expressions."""
    if not isinstance(value, str):
        return value
    whole = re.fullmatch(r"\$\{\{(.*)\}\}", value.strip(), re.S)
    if whole and "}}" not in whole.group(1):
        return evaluate(whole.group(1), context)

    def text(match):
        result = evaluate(match.group(1), context)
        if result is None:
            return ""
        if isinstance(result, bool):
            return "true" if result else "false"
        return str(result)

    return re.sub(r"\$\{\{(.*?)\}\}", text, value)


def check_concurrency(workflow, args):
    """Simulates runs to check which ones share a group and cancel.

    Each push to main must get its own group: in a shared group, a third
    push cancels a queued second one. Commits on one pull request share a
    group with cancel-in-progress, so a new commit replaces the old run.
    """
    concurrency = workflow.get("concurrency")
    if not isinstance(concurrency, dict) or "group" not in concurrency:
        raise CheckFailed("workflow must set concurrency.group")

    def run(event, ref, run_id):
        context = {"github": {"workflow": workflow.get("name", ""), "event_name": event, "ref": ref, "run_id": run_id}}
        group = render(concurrency["group"], context)
        cancel = render(concurrency.get("cancel-in-progress", False), context)
        return str(group), cancel in (True, "true")

    push_a, push_b = run("push", "refs/heads/main", "101"), run("push", "refs/heads/main", "102")
    pr_a, pr_b = run("pull_request", "refs/pull/7/merge", "103"), run("pull_request", "refs/pull/7/merge", "104")
    other_pr = run("pull_request", "refs/pull/8/merge", "105")

    problems = []
    if push_a[0] == push_b[0]:
        problems.append("two pushes to main share concurrency group %r; a queued push run can be canceled" % push_a[0])
    if pr_a[0] != pr_b[0]:
        problems.append("commits on one pull request get different groups (%r, %r); superseded runs are not canceled" % (pr_a[0], pr_b[0]))
    if not pr_a[1]:
        problems.append("pull request runs must set cancel-in-progress")
    if pr_a[0] == other_pr[0]:
        problems.append("different pull requests share concurrency group %r" % pr_a[0])
    if pr_a[0] in (push_a[0], push_b[0]):
        problems.append("a pull request run shares a group with a push run: %r" % pr_a[0])
    return problems


# Activity types pull_request runs on when `types` is omitted.
DEFAULT_PR_TYPES = {"opened", "reopened", "synchronize"}
FILTERS = {"branches", "branches-ignore", "paths", "paths-ignore"}


def triggers(workflow):
    """Returns the `on` block as a mapping of event to settings.

    PyYAML reads the bare `on` key as boolean true. A string or list of
    events becomes a mapping with no settings.
    """
    on = workflow.get("on", workflow.get(True))
    if isinstance(on, str):
        return {on: None}
    if isinstance(on, list):
        return {event: None for event in on}
    if isinstance(on, dict):
        return on
    raise CheckFailed("workflow has no `on` triggers")


def check_triggers(workflow, args):
    """Checks that every pull request, whatever its base, and each push to
    main run the workflow."""
    events = triggers(workflow)
    problems = []

    if "pull_request" not in events:
        problems.append("no pull_request trigger")
    else:
        pr = events["pull_request"] or {}
        filters = sorted(set(pr) & FILTERS)
        if filters:
            problems.append("pull_request has filters: " + ", ".join(filters))
        if "types" in pr:
            types = pr["types"] if isinstance(pr["types"], list) else [pr["types"]]
            if not DEFAULT_PR_TYPES <= set(types):
                problems.append(
                    "pull_request types must include %s, found %s"
                    % (", ".join(sorted(DEFAULT_PR_TYPES)), ", ".join(map(str, types)))
                )

    if "push" not in events:
        problems.append("no push trigger")
    else:
        push = events["push"] or {}
        if push.get("branches") != ["main"]:
            problems.append("push branches are %r, expected ['main']" % push.get("branches"))
        filters = sorted(set(push) & (FILTERS - {"branches"}))
        if filters:
            problems.append("push has filters: " + ", ".join(filters))
    return problems


MATRIX_SUITE = re.compile(r"\$\{\{\s*matrix\.suite\s*\}\}")


def check_matrix(workflow, args):
    """Checks that every matrix suite runs and that its failure fails CI.

    The matrix may hold only the `suite` list (no include or exclude), the
    job must not use fail-fast, and one step must run
    `nix develop -c bats <matrix.suite>` with nothing else on the line. No
    job or step may set continue-on-error or an `if` condition.
    """
    problems = []
    for name, job in suite_jobs(workflow):
        strategy = job["strategy"]
        extra = sorted(set(strategy["matrix"]) - {"suite"})
        if extra:
            problems.append("job %s: matrix may only define suite, found %s" % (name, ", ".join(extra)))
        if strategy.get("fail-fast", True) is not False:
            problems.append("job %s must set fail-fast: false so every suite reports" % name)
        if job.get("continue-on-error", False) is not False:
            problems.append("job %s must not set continue-on-error" % name)
        if "if" in job:
            problems.append("job %s must not set an if condition" % name)

        # Environment variables bound to ${{ matrix.suite }}, step or job level.
        def suite_vars(env):
            return {key for key, value in (env or {}).items() if MATRIX_SUITE.fullmatch(str(value).strip())}

        job_vars = suite_vars(job.get("env"))
        bats_steps = []
        for index, step in enumerate(job.get("steps") or []):
            label = step.get("name") or step.get("uses") or "step %d" % (index + 1)
            if step.get("continue-on-error", False) is not False:
                problems.append("job %s, %s: must not set continue-on-error" % (name, label))
            if "bats" in str(step.get("run", "")):
                bats_steps.append((label, step))
        if len(bats_steps) != 1:
            problems.append("job %s must have exactly one step that runs bats, found %d" % (name, len(bats_steps)))
            continue

        label, step = bats_steps[0]
        if "if" in step:
            problems.append("job %s, %s: must not set an if condition" % (name, label))
        variables = job_vars | suite_vars(step.get("env"))
        suite_args = [r"\$\{\{\s*matrix\.suite\s*\}\}"] + [r"\$\{?%s\}?" % re.escape(var) for var in variables]
        pattern = r'nix develop -c bats (?:"(?:%s)"|(?:%s))' % ("|".join(suite_args), "|".join(suite_args))
        command = str(step["run"]).strip()
        if not re.fullmatch(pattern, command):
            problems.append(
                "job %s, %s: must run exactly 'nix develop -c bats \"$SUITE\"' with SUITE set to "
                "${{ matrix.suite }}, found %r" % (name, label, command)
            )
    return problems


PINNED_ACTION = re.compile(r"[\w.-]+/[\w./-]+@[0-9a-f]{40}")


def action_references(node):
    """Yields every value of a `uses` key anywhere in the parsed workflow."""
    if isinstance(node, dict):
        for key, value in node.items():
            if key == "uses":
                yield value
            else:
                yield from action_references(value)
    elif isinstance(node, list):
        for item in node:
            yield from action_references(item)


def check_pins(workflow, args):
    """Checks that each action is pinned to a full commit SHA with the
    release tag in a trailing `# v<version>` comment on the same line.

    References come from the parsed workflow, so flow-style steps and
    quoted keys count. Comments are not part of the YAML data, so the
    version comment is matched in the raw text.
    """
    text = pathlib.Path(args.workflow).read_text(encoding="utf-8")
    references = list(action_references(workflow))
    if not references:
        return ["no action references (uses) found"]
    problems = []
    for reference in references:
        if not isinstance(reference, str) or not PINNED_ACTION.fullmatch(reference):
            problems.append("not pinned to a full commit SHA: %s" % reference)
        elif not re.search(re.escape(reference) + r"(?![\w.-])[^#\n]*#\s*v\d", text):
            problems.append("no '# v<version>' comment after %s" % reference)
    return problems


CHECKS = {
    "concurrency": check_concurrency,
    "matrix": check_matrix,
    "pins": check_pins,
    "suites": check_suites,
    "triggers": check_triggers,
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
