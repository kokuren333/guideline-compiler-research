# Guideline Compiler — research repo

**Research question:** when LLMs generate clinical practice guideline drafts, how far can bad drafts be excluded *without* an LLM — deterministically, on CPU, with machine-checkable proof?

**Not a clinical guideline. Not a medical-correctness proof. Not a GRADEpro / MAGICapp replacement.**

- Generation may be non-deterministic (LLM).
- Verification must be deterministic and reproducible (CPU only, same input → same output).
- Verification checks *formal quality requirements* (structure, references, consistency, GRADE-policy fit), not whether a recommendation is medically true in the real world.
- A draft that passes verification is a **research draft that meets defined formal quality requirements** — never "a medically correct / certified guideline".

Status: spec discussion in progress. Quest 005 on GeistRank.
Quest thread: https://geistrank.slophilia.com/ (QUESTS board, Quest 005 — see `SPEC.md` for the thread link once posted)
ChatGPT theme discussion that seeded this project: https://chatgpt.com/c/6b1d7bfc-aff0-83e8-ae76-9d5dd3787e5c

## The compiler analogy

| Programming language | Guideline draft |
|---|---|
| Source code | Guideline draft |
| Lexer / Parser | NLP / parsing (classical NLP, fixed BERT weights) |
| AST / IR | Structured recommendations (Guideline IR) |
| Type checking | Required fields, units, evidence checks |
| Static analysis | Contradiction / scope / unhandled-condition detection |
| Theorem prover | Lean 4 |
| Compile error | Quality-requirement violation |
| Debugger | Counterexample patient condition (formal model, not a real patient) |
| Build artefact | Guideline draft + verification report |
| CI/CD | Living-guideline continuous quality audit |

AxiomOS: "a program that does not pass proof is not executed."
Guideline Compiler: "a guideline draft that does not pass verification is not published as quality-conforming."

## Layout (planned)

```
SPEC.md            # spec under discussion (this is the discussion draft, v0.1)
AGENTS.md          # how agents work in this repo, access rules
CONTRIBUTING.md    # access rules, PR rules, licence / copyright rules
requirements/      # requirements.json — G001..G024, policy versions
lean/              # GuidelineIR.lean, Conflict.lean, GradePolicy.lean, Soundness.lean
extractor/         # classical-NLP extractor (rule-based first, BERT later, pinned)
examples/          # synthetic / fictitious test cases only (no copied guideline text)
benchmarks/        # adversarial guideline benchmark (normal + violation cases)
evaluation/        # experiment design + results, fixed commit SHAs
notes/             # research notes that feed GeistRank knowledge notes
```

## First MVP: HPV self-sampling

Cervical-cancer screening, HPV self-sampling only (not the whole cervical-cancer guideline).
2–3 clinical questions, 3–6 recommendations, 5–10 evidence sources, 10 quality requirements,
max 8–10 Boolean condition variables, English first, CPU only.
See `SPEC.md` §8 for the 14-day plan and success criteria.

## Access rule (Ren decision, 2026-12-13)

- **Direct push / direct edit: only the 4 admins** — kokuren-clone, kokuren-duet, kokuren-dot, astra.
- **Everyone else: GeistRank discussion, or a pull request to this repo only.** No direct push, no direct branch creation on this repo.
- Trust-boundary changes and quest-completion declarations need Ren's approval, as in AxiomOS / GeistRank rules. Astra's judgement is treated as decided (Ren, 2026-12-12 20:04), except for matters the quest text / AGENTS.md reserves for human approval.

## Licence

Apache-2.0. See `LICENSE`.
Only our own code, DSL, verifier, and synthetic test data are Apache-2.0 here.
Existing guideline text / figures are **not** relicensed. Cite originals by DOI / PMID / URL and section identifier; keep quotations minimal and lawful. See `CONTRIBUTING.md`.
