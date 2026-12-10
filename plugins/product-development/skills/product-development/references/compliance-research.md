# Compliance Research

Load this reference when a requirement, decision or open question depends on a law, regulation, standard, certification scheme, platform policy or security framework. Terms follow the skill's glossary, [CONTEXT.md](../CONTEXT.md).

## Research charter

Before researching, write a short charter and show it to the maintainer, who may add or exclude context:

- **Question:** what must be known, in one sentence.
- **Scope:** the jurisdictions, standards, versions and platforms in play.
- **Sources:** where to look first.
- **Constraints and non-goals:** what the research does not cover, such as giving legal advice.

Run the research in a subagent where the harness supports it, such as the `product-researcher` agent. It receives the charter and this reference, and returns findings with primary sources.

## Sources

Use primary sources: the text of the law or regulation, the standard as its body publishes it, a regulator's own guidance, the platform's published policy. Secondary sources, such as articles or vendor summaries, may point to a primary source but never stand in for one; label any claim that rests on one alone.

Cite each source with a direct link, the section or clause, and its version or the date it was read.

## Where citations go

Claims that land in a spec, TRD or ADR cite primary sources there, in the document itself. That holds for a delta whose text will enter the feature spec. Exploratory notes can carry their citations in a research note (type `research-note`) or in the PR.

## Route the findings

Separate what this change must do from what belongs elsewhere:

- **This change:** a requirement in the PRD, a decision in the TRD ([tech-decisions.md](tech-decisions.md)) or a delta.
- **Not yet known:** an open question with a blocking level and resolution `research` or `maintainer decision` ([open-question-triage.md](open-question-triage.md)).
- **Later or downstream work:** a deferral to a shaping item or delivery-plan step, or a comment drafted for the downstream owner ([downstream-comments.md](downstream-comments.md)).

## No overclaims

Never claim certification, compliance or legal sufficiency. Write what the product does and which clause it addresses: "Invitation emails include an unsubscribe link, as [clause] requires", not "the product is compliant with [law]". A claim of certification or legal sufficiency needs the maintainer's separate approval, on the evidence of whoever the project relies on for that judgment, and records that approval where the claim is made.
