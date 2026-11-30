# Product documents form one OKF bundle

The product-development skill treats `docs/product/` as one Open Knowledge Format (OKF) v0.3 bundle. `docs/product/index.md` is the bundle root and declares `okf_version: "0.3"`. Every directory gets a generated `index.md`; below the root these are plain listings without front matter. Each feature directory is a self-contained subtree with its own `log.md`, and a feature's metadata lives in the front matter of its feature spec overview, `<feature-id>-spec.md`.

A document's `type` comes from a closed list: `constitution`, `vision`, `research-note`, `idea`, `shaping`, `feature-spec-overview`, `feature-spec-facet`, `prd`, `trd`, `delta`, `story`, `delivery-plan`, `open-questions`. Values are lowercase kebab-case. What a facet spec covers, such as a workflow, a contract or a user type, goes in open `tags`. A closed type list lets checks and agents rely on a fixed set of document kinds; open tags let each product describe its facets in its own words.

OKF `status` follows from the document's path: `draft` in `ideas/` and `shaping/`, `stable` for ratified changes and feature specs, and `deprecated` for archived changes. The path is the authority, as ADR 0001 (stage directories carry authority) records; `status` mirrors it for OKF consumers, and a check fails when the two disagree.

## Considered options

- **No OKF profile.** Rejected: agents would keep navigating by directory listings alone, and nothing would check that a document's kind and readiness match where it sits.
- **One bundle per feature.** Rejected: foundation documents, ideas and shaping would sit outside every bundle, and links between features would cross bundle boundaries.
- **An open `type` vocabulary.** Rejected: checks and agents can't rely on a kind they don't know, and near-duplicate types drift apart.
- **Front matter on every Markdown file.** Rejected: OKF v0.3 does not require it. A file without a `type` is not a concept, so `README.md` and `AGENTS.md` keep their roles, and `.feature` files stay assets.

## Consequences

- ADRs, engineering references and test code stay outside `docs/product/`; links to them are external links, which OKF consumers accept even when broken.
- `index.md` and `log.md` are reserved names at every level. Only the bundle-root `index.md` carries front matter.
- Moving a document between stages changes its `status` in the same pull request.
- The profile reference, `references/okf-profile.md` in the skill, describes the index generator and the profile checks, `scripts/okf-profile.py`. The profile checks stay separate from generic OKF conformance, which the upstream validator checks.
