# Retrofit

Load this reference when a project adopts the skill after its code exists: its features are real but undocumented, or documented only in other formats, such as Spec Kit, OpenSpec, design and plan files from other agent workflows, or old wikis. A retrofit takes the project from "a codebase" to a set of features in the right stages. Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

Specs written with version 0.1.0 of this skill are converted by modernization ([modernization.md](modernization.md)), not by a retrofit. A retrofit routes the features that have them there.

## How it runs

The agent drafts and the maintainer decides. A retrofit runs four steps in order: a braindump with the maintainer, the feature lenses, one feature inventory the maintainer approves, and routing. It seeds ideas, shaping documents and research notes; it ratifies nothing.

Two rules hold throughout:

- Specs in other formats count as evidence for shaping. Code alone never admits a spec to `features/` (`SKILL.md`, Stages): behavior that exists only in code enters through `shaping/` or `ideas/`, and a change whose code has already shipped still goes through promotion.
- Market and positioning details found along the way, such as segments, competitors, pricing comparisons and survey results, go to research notes in `docs/product/research/`, as [product-vision.md](product-vision.md#market-context-research-note) describes. Name each note for when its evidence was gathered and record where each detail came from.

Before step 1, if `docs/product/` lacks the 0.2.0 scaffold, run `"<skill-dir>/scripts/init.sh" .` from the project root; it never overwrites. The Foundation Gate blocks drafting a PRD, not ideas or shaping, so a retrofit can run before the constitution and vision exist.

### When the project used version 0.1.0

A project can mix 0.1.0 feature folders with undocumented features. Prepare the other files 0.1.0 left as modernization's setup describes ([modernization.md](modernization.md#before-step-1)):

- **Before seeding, reconcile `docs/product/AGENTS.md` and `docs/product/README.md`** when they are present, in the retrofit PR or a PR of its own before it. `scripts/init.sh` keeps them, and their 0.1.0 instructions still tell agents to edit PRDs in place under `features/`.
- **Before the retrofit PR's profile check, prepare a 0.1.0 constitution and vision** when the project has them. They have no front matter until that setup adds it, so the check fails on them. Give both front matter ([okf-profile.md](okf-profile.md#front-matter)), and split a 0.1.0 vision in its own PR ([product-vision.md](product-vision.md#splitting-an-existing-vision)). Then regenerate the indexes, since the front matter moves both into the root index.

## The four steps

### 1. Maintainer braindump

The agent interviews the maintainer the way the Vision Grill does ([product-vision.md](product-vision.md#vision-grill-workflow)): repo evidence first, then one question at a time, asking only what the repository can't answer. Cover what the product does, for whom, which parts matter and which are dead, and where any prior specs live.

Label each claim in the braindump notes as the Vision Grill labels its synthesis: `Source-backed`, `User-stated`, `Assumption` or `Open question`. The notes are working material, like the inventory: each lens subagent gets a summary of them, and they leave nothing in `docs/product/` except the research notes their market details go to. The braindump approves no vision; what it learns about the product's purpose and audience is evidence for the Vision Grill later.

After the braindump, check the large-codebase thresholds ([Large codebases](#large-codebases)).

### 2. Feature lenses

A feature lens is one discovery strategy, run by its own subagent. Each lens reports candidate features with evidence, in the report format of [Lens prompt templates](#lens-prompt-templates). There are eight:

- **Domain model**: entities, their operations, and entities nothing uses.
- **Screens and flows**: routes, screens and the flows a user completes in each client.
- **API and CLI surface**: public endpoints, API schemas, CLI commands and SDK exports.
- **Jobs and integrations**: scheduled jobs, queue workers, webhooks and third-party clients.
- **Roles and feature flags**: permissions, plans and entitlements, and flags with what they gate.
- **Tests**: the behavior tests pin, by test name.
- **Prior specs**: Spec Kit, OpenSpec, design and plan files, wikis, and 0.1.0 feature folders.
- **History**: pull requests, conventional-commit scopes and `git blame`.

Dispatch one subagent per lens, in parallel where the harness allows. Give each the shared preamble, the braindump summary, the scope to read, its lens template and the report format. The scope covers every app and package in the retrofit, plus the shared root files and the whole repository's history. The main context reads the eight reports, not the code. Where the harness has no subagents, run the lenses one at a time in the main context and keep only each report.

An `@feature` tag or a `features/<feature-id>/` path in code is evidence for any lens ([feature-tags.md](feature-tags.md)). Tags are optional: an untagged codebase is a supported starting point.

### 3. Feature inventory

The agent reconciles the lens reports into one inventory: the candidate features, their evidence and the code they span. Reconciling merges a candidate that several lenses found, splits one that mixes unrelated behavior, names each the way its users would, and proposes a destination for each (step 4). Disagreements between lenses and thin evidence become questions for the maintainer.

The maintainer reviews the inventory: renaming, merging, splitting or striking candidates, changing destinations. A struck candidate, such as dead code, stays listed with its reason, so the approval shows what was left out. Then the maintainer approves it. Approval sets scope for the retrofit only. It ratifies nothing, and no feature reaches `features/` without a promotion PR.

The inventory is working material. It lists code, which nothing in the product bundle does ([feature-tags.md](feature-tags.md#what-stays-out-of-the-feature-bundle)), and has no OKF type, so it stays outside `docs/product/` and never merges to the default branch. It is deleted once its features are seeded: each idea and shaping document written, and each feature routed to modernization listed in the retrofit PR. Use the format of the [example inventory](#the-inventory).

### 4. Routing

Each approved feature goes to one of three places:

| Destination | When the feature |
|-------------|------------------|
| Modernization | Has 0.1.0 specs: a feature folder under `docs/product/features/` with a PRD and a TRD |
| `shaping/` | Has behavior that needs to be written up and ratified |
| `ideas/` | Is only a direction: half-built work behind a flag that is off, or an intent the maintainer has not committed to |

**Modernization.** Follow [modernization.md](modernization.md), one feature folder at a time. The retrofit writes nothing for it; the retrofit PR lists it with its lens evidence, a starting point for modernization's accounting.

**`shaping/`.** Start `shaping/{feature}--{change}/` with a shaping document that writes up the behavior as the feature's first change, named for what it delivers ([changes-and-deltas.md](changes-and-deltas.md#naming)).

- Its provenance record ([changes-and-deltas.md](changes-and-deltas.md#provenance)) carries the lens evidence: the packages and API surfaces the behavior spans under Current artifacts, and the tests, pull requests and prior specs under Evidence, each linked. It names no list of code files.
- A prior spec in another format is quoted or linked as evidence; it is not a requirement.
- From there the change follows the lifecycle: PRD, TRD, stories and scenarios drafted and approved in `shaping/`, then its promotion PR.

**`ideas/`.** Write `ideas/{idea}.md` with the evidence found.

**Behavior that was already live.** A change in `shaping/` whose behavior was already live when the retrofit found it has no settled path to Shipped: the skill does not yet say what evidence establishes Shipped for it, or which release check comes before recording that historical signal. For such a change this guide stops at the promotion PR:

- The handoff still applies as for any ratified change: draft it when the promotion PR merges, and send it once the implementation-level check passes ([implementation-handoff.md](implementation-handoff.md)).
- The change stays Ratified. Record no Shipped entry in the feature log, and fire no ship signal for behavior that is already live.
- Canonization starts only from Shipped, so a prior spec of that behavior stays too.

Questions the maintainer can't answer yet go to the shaping document they concern, or to the register, `docs/product/open-questions.md`, with a blocking level and a resolution method ([open-questions.md](open-questions.md#homes)).

Retiring any existing document, such as a Spec Kit spec, an OpenSpec change or a design file, needs the maintainer's approval, under the modernization guide's rules ([modernization.md](modernization.md#7-retire-artifacts-with-approval)). A prior spec of shipped behavior therefore stays until canonization puts its content in the feature spec; a plan or design file can retire once its content is in a shaping document, an ADR or a feature log.

## Large codebases

After the braindump, the agent recommends the [`wayfinder`](https://github.com/mattpocock/skills/tree/main/skills/engineering/wayfinder) skill by Matt Pocock when at least two of these hold:

- more than 5 apps or packages;
- more than about 1,000 source files;
- more than one surface, such as web and mobile, or an API and a CLI;
- two or more sources of prior specs;
- more than about 10 candidate features.

The agent never invokes `wayfinder`, which has `disable-model-invocation`. The agent explains why it is recommending it, naming the thresholds that hold, and the user invokes it. This repository doesn't ship it; install it from its public source if wanted.

`wayfinder` charts a large piece of work as a map of decision tickets on the project's issue tracker and resolves them one at a time. Its map can settle how to scope the lenses, such as which apps each lens reads; it is not the feature inventory and approves nothing.

On a GitHub-backed tracker, `wayfinder` creates the map and child issues, and those are GitHub writes (`SKILL.md`, GitHub Writes). The user invoking it starts it, but the maintainer must still see and approve each GitHub write it makes, as for any helper workflow; when recommending it, the agent says so. Operations on a local Markdown tracker write nothing to GitHub and fall outside that rule.

The four steps work without it. When `wayfinder` is not installed, or the user declines it, continue with step 2 as written: one subagent per lens. In a large codebase each lens subagent reads package by package as needed, and still reads the shared root files, such as root-level spec directories and configuration, and the whole repository's history, so material outside any package is not missed. Step 3 reconciles the eight reports as usual.

## Lens prompt templates

Every lens subagent gets this preamble, then its lens template:

```text
You are one feature lens in a retrofit of {product}. Work read-only: change no file and write nothing to GitHub.
Braindump summary: {summary}
Scope: {apps, packages or paths to read}, package by package, plus the shared root files and the whole repository's history
A candidate feature is behavior the product's users can see or rely on, named the way they would name it.
Cite each piece of evidence as a file and line, a pull request or a commit.
Report candidate features with evidence in the report format below, and nothing else. If the lens finds nothing, say so in one line.
List any market or positioning detail you find under "Market and positioning", with its source.
```

Report format:

```markdown
| Candidate feature | What it does | Evidence | Code it spans | Confidence | Ask the maintainer |
|-------------------|--------------|----------|---------------|------------|--------------------|
| recurring-tasks | Repeats a task on a schedule | `Recurrence` entity, `packages/api/src/recurrence/model.ts:12` | `packages/api/src/recurrence/` | high | Is "every weekday" still supported? |
```

Confidence is `high`, `medium` or `low`.

### Domain model

```text
Lens: domain model.
Read the data model: schema files, database schema changes, ORM entities, core types and the names the code gives them.
Group entities into candidate features: an entity users create, change or see, with the operations on it.
Note entities that nothing reads or writes, as possibly dead.
Return candidate features with evidence: each entity, its file and line, and the operations found.
```

### Screens and flows

```text
Lens: screens and flows.
Read each client app's routes, screens, navigation and forms.
Trace each flow a user can complete, from where it starts to what it produces.
Note screens no navigation reaches, as possibly dead.
Return candidate features with evidence: each route or screen, its file, and the steps of its flow.
```

### API and CLI surface

```text
Lens: API and CLI surface.
Read public endpoints, API schemas such as OpenAPI or GraphQL, CLI commands and flags, SDK exports, and webhooks the product sends.
Group operations into candidate features by what a caller achieves with them.
Return candidate features with evidence: each operation or command, its file and line, and who calls it.
```

### Jobs and integrations

```text
Lens: jobs and integrations.
Read scheduled jobs, queue consumers, workers, webhooks received and third-party API clients.
For each, find its trigger and what a user sees as a result.
Return candidate features with evidence: each job or integration, its trigger, its file and line, and its user-visible result.
```

### Roles and feature flags

```text
Lens: roles and feature flags.
Read permission checks, roles, plans and entitlements, and feature-flag definitions with their values per environment where the repository holds them.
For each, find what it gates.
Mark behavior behind a flag that is off everywhere.
Return candidate features with evidence: each role, plan or flag, what it gates, and its file and line.
```

### Tests

```text
Lens: tests.
Read test names, describe blocks, end-to-end and acceptance tests, and test fixtures.
A test pins behavior someone cared about; group tests by the behavior they pin.
Note skipped or disabled tests.
Return candidate features with evidence: each test file and the test names that state the behavior.
```

### Prior specs

```text
Lens: prior specs.
Find specs in other formats: Spec Kit (such as .specify/ and specs/), OpenSpec (openspec/), design and plan files from other agent workflows, wikis, and READMEs that describe behavior.
Also find feature folders written with version 0.1.0 of the product-development skill: docs/product/features/{feature}/ holding a PRD.md and a TRD.md.
For each document, give its format and date, and whether the code shows it shipped.
Return candidate features with evidence: each document, its path, and what it specifies. Flag each 0.1.0 feature folder.
```

### History

```text
Lens: history.
Read merged pull requests (titles and descriptions), conventional-commit scopes, and git blame on the files that changed most.
Group the work into candidate features by scope and by the files changed together.
Note areas with no commits for a long time, as possibly dead.
Return candidate features with evidence: each scope or pull request, its commit count and date range, and the files it touched.
```

## Finishing the retrofit PR

The retrofit PR writes the seeded ideas, shaping documents and research notes, and lists each feature routed to modernization. Opening it waits for the maintainer's approval, like every write to GitHub (`SKILL.md`, GitHub Writes), and the maintainer merges it. Its body lists each approved feature with its destination and records the maintainer's approval of the inventory; the inventory itself is deleted.

Prepare a 0.1.0 constitution and vision first, since the profile check fails without their front matter ([When the project used version 0.1.0](#when-the-project-used-version-010)). Then, from the project root:

1. Regenerate both indexes, the bundle's and the open-questions index ([open-questions.md](open-questions.md#the-index-generator)). A question recorded during the retrofit leaves the open-questions index stale until then.
2. Run the checks: the profile check, the pinned upstream validator ([okf-profile.md](okf-profile.md#checks)) and the open-questions check.

Give each command except the validator one `--pending` for each 0.1.0 feature folder awaiting modernization, as [modernization.md](modernization.md#how-it-runs) describes:

```bash
python3 "<skill-dir>/scripts/okf-profile.py" index --pending {unconverted} docs/product
python3 "<skill-dir>/scripts/open-questions.py" index --pending {unconverted} docs/product
python3 "<skill-dir>/scripts/okf-profile.py" check --pending {unconverted} docs/product
python3 /tmp/okf-validate.py docs/product
python3 "<skill-dir>/scripts/open-questions.py" check --pending {unconverted} docs/product
```

Without 0.1.0 folders, drop `--pending`.

Before asking the maintainer to merge, confirm:

- every approved feature is an idea, a change in `shaping/` or listed for modernization, and nothing new is in `features/`;
- each shaping document's provenance record carries its evidence;
- each market and positioning detail is in a research note;
- each retirement has the maintainer's approval;
- the inventory and the braindump notes are deleted, and no document in `docs/product/` carries the inventory's lists of code files.

## Worked example

A team task tracker has a web app, a CLI and a public REST API in three packages, about 600 source files, and a root-level `openspec/` directory from an earlier agent workflow. Its `docs/product/` holds only what version 0.1.0 left: `AGENTS.md`, `README.md` and one feature folder, `features/due-date-reminders/`. Setup runs `scripts/init.sh` and, before anything is seeded, the agent drafts the reconciled `AGENTS.md` and `README.md` from the current templates, keeping the project's own conventions, for the retrofit PR.

**1. Braindump.** The maintainer says the product serves small teams that plan work together; recurring tasks matter most; time tracking was started and paused; CSV import is dead and will be removed. They add that teams move to it from spreadsheets and that competing trackers charge per seat.

Two thresholds hold: more than one surface (a web app, a CLI and an API) and two sources of prior specs (the 0.1.0 folder and `openspec/`). The agent explains this and recommends that the user invoke `wayfinder`, noting that the project's tracker is on GitHub, so each map and child issue it would create needs the maintainer's approval first. The maintainer declines, and the retrofit continues without it.

**2. Lenses.** Eight subagents report, one per lens. Each reads the three packages one at a time, plus the shared root files and the whole repository's history, so the root-level `openspec/` sits in every lens's scope. The prior-specs lens flags the 0.1.0 folder and `openspec/specs/recurring-tasks/spec.md`; the roles-and-flags lens finds `time_tracking` off in every environment; the history lens finds 14 pull requests scoped `feat(recurrence)`.

### The inventory

**3. Inventory.** The agent reconciles the eight reports. The maintainer strikes `csv-import` and approves:

```markdown
# Feature inventory: team task tracker

Approved by the maintainer on 2026-11-26. The approval sets the scope of this retrofit only and ratifies nothing.

| Feature | What it does | Evidence | Code it spans | Destination |
|---------|--------------|----------|---------------|-------------|
| `due-date-reminders` | Reminds assignees before a task is due | 0.1.0 PRD and TRD in `docs/product/features/due-date-reminders/` (prior specs); hourly `ReminderJob` (jobs and integrations); `reminders.test.ts` (tests) | `packages/api/src/reminders/` | modernization |
| `recurring-tasks` | Repeats a task on a schedule | `openspec/specs/recurring-tasks/spec.md` (prior specs); `Recurrence` entity (domain model); `task repeat` command (API and CLI surface); 14 pull requests scoped `feat(recurrence)` (history) | `packages/api/src/recurrence/`, `packages/cli/src/commands/repeat.ts`, `apps/web/src/tasks/RepeatPicker.tsx` | `shaping/` |
| `time-tracking` | Logs time spent on a task | `time_tracking` flag off in every environment (roles and feature flags); `TimeEntry` table nothing reads (domain model); the maintainer calls it a direction, not a commitment (braindump) | `packages/api/src/time/` | `ideas/` |

Struck: `csv-import`, dead according to the maintainer (braindump); not routed.
Market and positioning: teams moving from spreadsheets and per-seat pricing at competitors, for a research note.
```

**4. Routing.** The retrofit PR:

- lists `due-date-reminders` for modernization, with its evidence; the checks name it with `--pending due-date-reminders`;
- carries the reconciled `docs/product/AGENTS.md` and `README.md`;
- starts `shaping/recurring-tasks--repeat-schedules/` with a shaping document whose provenance record names the packages it spans and links its evidence: the OpenSpec spec, the recurrence test file and the `feat(recurrence)` pull requests. The maintainer can't yet say whether "every weekday" is still a supported schedule, so the document records that as a design-level open question, and the regenerated register index lists it. The OpenSpec spec stays: it describes shipped behavior, so it can retire only once canonization puts its content in the feature spec, and then only with the maintainer's approval;
- writes `ideas/time-tracking.md`;
- writes `research/2026-11-24-positioning.md` with the spreadsheet and pricing details.

The recurring-tasks behavior was already live, so for that change the guide ends at its promotion PR, and no Shipped entry is recorded once it merges (step 4).

Once the PR is drafted, the inventory and the braindump notes are deleted. The skill's test fixture, `tests/fixtures/retrofit/`, is the seeded `docs/product/` bundle, less the reconciled `AGENTS.md` and `README.md`, which the modernization fixture covers; `tests/retrofit.bats` checks it.
