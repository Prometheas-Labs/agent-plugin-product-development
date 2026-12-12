# Fixture: open questions

`bundle/` is a small `docs/product/` bundle for `tests/open-questions.bats`. It holds the worked example in `references/open-questions.md` at step 2, before the promotion PR moves `invite-expiry`:

- `open-questions.md`: the register, with a product-wide release question that names only `shared-calendars/invite-expiry`, a release question answered by measurement after shipping that names a delivery-plan step, and empty index markers.
- `shaping/shared-calendars--invite-expiry/PRD.md`: an open design-level question (OQ-1) and an approved deferral (OQ-2).
- `shaping/shared-calendars--extend-invitations/extend-invitations.md`: the deferral's target row, linking back to OQ-2.
- `shaping/shared-calendars--decline-with-note/PRD.md`: an empty open-questions table.
- `features/shared-calendars/changes/archive/`: an archived change, which the index leaves out.

The tests copy the bundle to a temp directory and run `scripts/open-questions.py` against the copy.
