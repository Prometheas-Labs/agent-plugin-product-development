# Promotion Review

Load this reference when you review a promotion PR, as the `spec-reviewer` agent or in the main context. It is the checklist for that review. Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

Promotion review checks design authority, delta validity and overlap. Implementation review checks the code against the handoff ([implementation-handoff.md](implementation-handoff.md)); it is the implementation workflow's, not this one's. Review the PR's documents, not code or tests. A TRD's design is in scope; whether code follows it is not.

Run it in a sub-agent where the harness has one: it receives the promotion PR's diff, this checklist and the glossary, and returns findings with severity labels and citations.

The review is adversarial and advises the maintainer. It never replaces the maintainer's approval, which is the merge ([ratification.md](ratification.md)).

## Findings

Report findings first, most severe first. Give each one a severity label and a file and line citation:

- **BLOCKER**: the PR must not merge as it stands, such as a delta whose base text doesn't match the feature spec.
- **MATERIAL RISK**: the PR can merge, but the maintainer should decide on it first, such as a unit whose wording widens the PRD's requirement.
- **NON-BLOCKING**: worth fixing, changes nothing the maintainer ratifies, such as a broken link.

Say "No findings" for a section with none. Do not edit the PR.

## Checklist

### Authority

- [ ] Shaping content is not treated as binding. No ratified document cites a shaping document, an idea or a spike as the authority for a requirement. Links into `shaping/` are deferral targets or provenance, never requirements. ADRs and contracts the shaping document linked keep their own authority.
- [ ] The shaping document moves with the change or is absorbed into the PRD, and the PRD keeps the provenance record ([changes-and-deltas.md](changes-and-deltas.md#provenance)).
- [ ] No document says code, a spike or a prototype admits the spec. Behavior that exists only in code still enters through this PR.
- [ ] Outside `changes/{change}/`, the PR deletes the change's shaping directory and touches only:
  - the Ratified entry in the feature log;
  - the open-questions index, and the generated OKF indexes (`index.md`) of the directories it changes;
  - links into moved documents;
  - the target rows of deferrals the maintainer approved;
  - the app-local scenario files it lists;
  - for a new feature, the metadata-only feature overview, `log.md` and `changes/`;
  - when a split creates a feature, the Feature split entry the PR must add to the lineage log, `features/log.md` ([feature-bundles.md](feature-bundles.md#no-stub-bundles)).
- [ ] The open-questions index and the OKF indexes were regenerated before this review, so the diff under review is the one that merges ([ratification.md](ratification.md#1-prepare-the-promotion-pr)).
- [ ] Every moved document has OKF `status: stable`. No document carries a status field or changelog of its own ([feature-bundles.md](feature-bundles.md)).

### Deltas

- [ ] Each `MODIFIED` and `REMOVED` entry targets a real spec unit: its ID or whole-file path exists in the target feature spec, and its recorded base text matches the unit there, ignoring trailing whitespace.
- [ ] Each `ADDED` ID is free in the target feature, across its spec, its change archive and the changes in flight, unless the same change removes it there ([a move](changes-and-deltas.md#moving-a-unit)).
- [ ] Each `Section:` anchor is valid for the target document ([changes-and-deltas.md](changes-and-deltas.md#format)). A heading path, such as `Guests > Requirements`, matches exactly one heading. A plain title matches one heading, or none: then the unit starts a new section at the end of the document, as in a facet spec the change writes. An anchor that matches more than one heading fails, and so does a heading path that matches none.
- [ ] Every requirement the PRD adds, revises or removes has a delta entry with the same ID, and every delta entry traces to the PRD.
- [ ] Every story and scenario file in the change is a whole-file unit in a delta, and every app-local scenario file the change adds or changes is listed. A revised app-local file's recorded base text matches the file on the PR's base branch; an app-local scenario file the change adds has no base text and is absent there ([changes-and-deltas.md](changes-and-deltas.md#app-local-scenario-files)).
- [ ] A delta that writes a new facet spec opens with a `DOCUMENT` entry. A delta against another feature uses the feature-qualified target, `deltas/{feature-id}/{facet}.delta.md`.
- [ ] `Text:` and `New text:` read in durable tense ([feature-bundles.md](feature-bundles.md#durable-tense)): no "will", "now", "no longer" or "new".

### Scope

- [ ] The change does not duplicate an existing feature. Compare it with the feature overviews under `features/`; work on an existing feature is a change to that feature's bundle, never a new one beside it ([changes-and-deltas.md](changes-and-deltas.md#classifying-the-work)).
- [ ] The change does not silently expand. Every unit and every facet spec it writes traces to a PRD requirement inside the approved design, and none crosses the provenance record's non-goals and boundaries.
- [ ] The overlap report is in the PR, current for its head, and every overlap carries the maintainer's ordering or combination.

### Open questions and foundation

- [ ] The design-level check passed, and each deferral it relied on records a target and an approval ([open-questions.md](open-questions.md#deferral)).
- [ ] The PR lists what is still open at the implementation and release levels.
- [ ] The PRD's Constitution Alignment and Vision Alignment sections cite the current approved versions.

### Terminology

- [ ] The documents use the terms in the skill's glossary, `CONTEXT.md`. A word listed under _Avoid_ is not used as a name for that entry's concept, such as "sign-off" for ratification or "changelog" for the feature log. It stays correct when it names something else.
- [ ] Where the project keeps its own glossary, `docs/product/CONTEXT.md` or one that `CONTEXT-MAP.md` points to, its terms are used the same way, and terms it retired, such as a renamed role, do not appear.
