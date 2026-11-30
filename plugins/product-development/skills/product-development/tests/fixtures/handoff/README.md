# Fixture: the handoff for a feature's first change

`bundle/` is a `docs/product/` directory just after the promotion PR for `shared-calendars/event-invitations` merged. The change is the feature's first, so the feature overview is metadata-only and the change's deltas describe the spec to be. `tests/lifecycle-review-handoff.bats` runs the handoff's send condition on it with `scripts/open-questions.py`, and checks that every product document the example in `references/implementation-handoff.md` links exists here.

| Question | Blocking level | Role in the test |
|----------|----------------|------------------|
| `features/shared-calendars/changes/event-invitations/TRD.md#oq-1` | implementation | Holds the handoff until it is answered |
| `features/shared-calendars/changes/event-invitations/PRD.md#oq-1` | release | Carried in the handoff as an open release-level question |
| `open-questions.md#oq-1` | release | A product-wide question that names the change; also carried |
