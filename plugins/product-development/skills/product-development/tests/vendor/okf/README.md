# Vendored OKF v0.3 validator

`validate.py` is the upstream Open Knowledge Format v0.3 validator, copied unchanged from
[`skills/okf-generate/scripts/validate.py`](https://github.com/open-knowledge-format/open-knowledge-format/blob/527e81aff55992be21507e97004286789126f88c/skills/okf-generate/scripts/validate.py)
at commit `527e81aff55992be21507e97004286789126f88c`. Its SHA-256 is
`7f92df7d6a2118a5b7e5c388aa97de48f6ad31b942abc9e2fc7d344830661f49`.

It is test support: `tests/okf-profile.bats` runs it against the OKF profile fixture to show
that the fixture conforms to OKF v0.3, which is the second consumer named in the OKF profile
reference, `references/okf-profile.md`. It needs PyYAML, which the repository's Nix dev shell
provides.

The validator is licensed under the Apache License 2.0; `LICENSE.md` is the upstream licence
file from the same commit, copied byte for byte. Its SHA-256 is
`8c6db340475136df3c1201d458fa5755698eace76e510471ecc9d857d6083dac`. The repository's
`.gitattributes` exempts those two files, and nothing else, from whitespace checks, so
`git diff --check` accepts them as they are.

To move the pin, copy both files from the new commit, update the commit and both checksums
here, in `tests/okf-profile.bats` and in `references/okf-profile.md`.
