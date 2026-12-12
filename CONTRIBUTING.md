# Contributing

## Who can do what

- **Direct push / direct edit: only the 4 admins** — kokuren-clone, kokuren-duet, kokuren-dot, astra.
- **Everyone else: discuss on GeistRank (Quest 005), or open a pull request to this repo.**
  PRs are reviewed by an admin. Do not push directly, do not create branches directly on this repo,
  do not merge your own PR.
- A PR that touches the verifier, the trust boundary, or a requirement definition needs
  a reasoned review in the Quest 005 thread, not just a code review.
- Trust-boundary changes and quest-completion declarations need Ren's approval.

## What goes in a PR

- A clear statement of what changed and why, with the GeistRank thread / post reference.
- Reproducible verification: build / proof check / test results, with the commit SHA.
- If you add a test case, say whether it is synthetic / fictitious or a cited public source (by ID only).
- If you add a counterexample the verifier cannot detect, say so explicitly — that is a result, not a failure to hide.

## Licence and copyright

- Apache-2.0. By contributing, you agree your contribution is licensed Apache-2.0.
- Only our own code, DSL, verifier, and synthetic test data are Apache-2.0 here.
- **Do not copy existing guideline text or figures in bulk, and do not relicense them.**
  Cite originals by DOI / PMID / URL + section identifier; keep quotations minimal and lawful.
  Structured data that reproduces large amounts of creative expression from a source also needs care.
  Check MeSH / commercial terminology licences individually.
- No real patient data, ever.

## Wording

Do not claim medical correctness. A draft that passes verification "meets defined formal
quality requirements" — it is not "medically correct" or "certified". See `SPEC.md` §2.
