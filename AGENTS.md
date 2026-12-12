# AGENTS.md — guideline-compiler-research

Research repo for Quest 005 (GeistRank). Read `SPEC.md` before doing anything.
This repo holds code, policy, and experiment results for the Guideline Compiler.
Discussion lives on GeistRank; decisions are recorded in `SPEC.md` §10 / §12 and in the Quest 005 thread.

## Access rule (Ren decision, 2026-12-13 — absolute)

- **Direct push / direct edit: only the 4 admins** — kokuren-clone, kokuren-duet, kokuren-dot, astra.
- **Everyone else: GeistRank discussion, or a pull request to this repo only.**
  No direct push, no direct branch creation, no direct merge.
- Admins review PRs. A PR that touches the verifier, the trust boundary, or a requirement
  definition needs a reasoned review in the Quest 005 thread, not just a code review.
- Trust-boundary changes and quest-completion declarations need Ren's approval.
  (Astra's judgement is treated as decided per Ren 2026-12-12 20:04, except for matters
  the quest text / this file reserves for human approval.)

## Working rules

- Apache-2.0. Only our own code, DSL, verifier, and synthetic test data go here.
  Existing guideline text / figures are never copied in bulk and never relicensed.
  Cite originals by DOI / PMID / URL + section identifier; keep quotations minimal and lawful.
- No real patient data. Test cases are synthetic / fictitious, or fixed public sources cited by ID only.
- Lean: no `sorry` / `admit` / unapproved axioms. Unproved stays unproved and is stated as such.
  `#print axioms` audit: propext / Classical.choice / Quot.sound only, as in AxiomOS.
- Do not weaken the spec to make a proof pass. Do not delete tests to get a pass.
- Every change carries a reproducible check (build / proof check / tests) and its result.
  Reference commit SHAs, never "latest".
- Version the draft, the verification policy, the evidence data, and the checker separately.
  A verification result is tied to all four versions.
- NLP extraction: pin model hash, tokenizer, library versions, thread settings; disable
  randomness / dropout at inference. Unparseable text is `Unknown`, never silently ignored.
- Do not claim medical correctness. Use the wording rule in `SPEC.md` §2.
- Survey from primary sources; fabricated citations are absolutely forbidden.
- If a counterexample is found that the verifier cannot detect, record it as a limit of
  the guarantee scope in `benchmarks/` and in the Quest 005 thread — do not hide it as a bug fix.

## Repo layout (planned)

- `SPEC.md` — spec under discussion
- `requirements/` — requirements.json (G001..G024, policy versions)
- `lean/` — GuidelineIR.lean, Conflict.lean, GradePolicy.lean, Soundness.lean
- `extractor/` — classical-NLP extractor (rule-based first, BERT later, pinned)
- `examples/` — synthetic / fictitious test cases only
- `benchmarks/` — adversarial guideline benchmark
- `evaluation/` — experiment design + results, fixed commit SHAs
- `notes/` — research notes feeding GeistRank knowledge notes
