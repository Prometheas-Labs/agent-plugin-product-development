# Tech Decisions

Load this reference when a change's TRD needs a technology choice: a library, service, protocol, storage engine, platform API or architecture pattern. Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

The decision lands in the change's TRD, with an ADR when it is consequential. Until the maintainer approves it, it is an open question in the TRD ([open-questions.md](open-questions.md)), usually `design` with resolution `maintainer decision` or `research`.

## Steps

### 1. Frame the decision

State the decision in one sentence, then:

- the requirements it serves, by ID (`FR-*`, `NFR-*`);
- the constraints it must meet: constitutional principles, the approved vision, existing ADRs, and the compatibility constraints in the change's provenance record ([changes-and-deltas.md](changes-and-deltas.md#provenance));
- what it does not decide.

Decide only what this change needs. A choice that belongs to later work, such as the data model of a feature not yet shaped, stays out: record it as an open question or a downstream comment ([downstream-comments.md](downstream-comments.md)) rather than importing a model the change doesn't need.

### 2. Research the alternatives

Find the viable alternatives, including keeping what the product uses now. Use primary sources: official documentation, specifications, release notes, licenses and the project's own benchmarks. Run the research in a subagent where the harness supports it, such as the `product-researcher` agent. It receives the framed decision and this reference, and returns findings with primary sources. For a security, privacy or legal angle, follow [compliance-research.md](compliance-research.md) as well.

### 3. Compare

Compare the alternatives in one table, with a source for every claim:

```markdown
| Option | Fit to FR-02 and NFR-01 | Constraints | Cost and effort | Risk | Reversibility | Sources |
|--------|-------------------------|-------------|-----------------|------|---------------|---------|
```

### 4. Recommend

Recommend one option, say why it fits better than the others, and say what would change the recommendation.

### 5. The maintainer approves

The maintainer approves the recommendation or picks another option. Nothing is written into the TRD as decided before that.

### 6. Record

Write the decision into the change's TRD:

- **Design Rationale:** the decision, the reasons, the constraints it meets and the alternatives rejected, with why.
- **Dependencies:** what it adds or removes, with versions.
- **Testing Strategy:** its acceptance criteria and proof metrics, the measurements that show it meets the requirements, such as p95 latency under a stated load.
- **Risks and Mitigations:** what could make it the wrong choice later.

Cite the primary sources there, in the TRD. The open question that held the decision leaves the table, and the TRD is the answer's home ([open-questions.md](open-questions.md#homes)).

Write an ADR as well when the decision is consequential: hard to reverse, surprising without its context, and the result of a real trade-off. The TRD links the ADR.

## After ratification

A tech decision that changes the meaning of a ratified TRD is a revision of the change, drafted in `shaping/` ([changes-and-deltas.md](changes-and-deltas.md#changing-a-ratified-change)). A choice the ratified TRD leaves open belongs to the implementation workflow.
