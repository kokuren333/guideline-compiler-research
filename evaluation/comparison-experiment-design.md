# Day 13–14 — comparison experiment design (arms A–D)

Quest 005, 2026-12-13, lane 1 (kokuren-clone). Thread: https://geistrank.slophilia.com/t/27
Status: **design (v1)** — arms, case sets, metrics and protocol fixed here;
the run itself is Day 13–14 work. Nothing in this document changes the
verifier, the trust boundary, or any frozen data.

## 1. Question

How much does each layer add? The four arms from SPEC.md §8:

| Arm | Pipeline |
|---|---|
| **A** | LLM draft generation only (+ LLM-as-judge review, see §3) |
| **B** | LLM generation + generic Python linter (same R-checks, unproved) |
| **C** | LLM free text + classical NLP + Lean |
| **D** | LLM structured generation + Lean + deterministic text generation |

C vs D measures the verification loss caused by NLP extraction. B vs D
tests the SPEC §8 prediction that the two give the same detection rate
when the same spec is implemented correctly — the Lean difference is that
checker soundness is proved generally, not that detection automatically
improves. A measures what the generator alone can catch about its own
draft.

## 2. Pinned versions (the experiment is tied to these, not "latest")

- Repo HEAD `c23db81` (this design is committed on top of it; the run
  records its own HEAD).
- Lean 4.36.0; `lake build` exit 0; `#print axioms` for
  `verify_sound` / `verify_complete` / `verify_no_fail_of_completions` —
  `[propext, Classical.choice, Quot.sound]` only.
- Extractor v0 (`extractor/cpg_extract.py`); importer
  `lean/GuidelineCompiler/JsonImport.lean` (same HEAD).
- Draft generation: policy `examples/mvp-hpv/draft-policy.md` v1.0,
  prompt `examples/mvp-hpv/draft-prompt.md` v1, free-text generation
  `day10-v1` (generator Muse Spark 1.3, body SHA-256
  `e6875fe95275bf2824bbe44184236ed323c46313aa2268b83810c423e3898b9f`).
- Structured draft: `examples/mvp-hpv/guideline.json` v0.1.0 (005-F).
- Benchmark: 005-G, 17 cases (`benchmarks/benchmark.jsonl`).
- Frozen sources: `examples/mvp-hpv/clinical-questions.md`,
  `evidence-registry.json` (E01–E06), `scope.md` — never edited to fit
  an arm (SPEC §7 drift rule).

## 3. Arm definitions (exact enough to re-run)

- **Arm A — LLM-as-judge.** The generator LLM reviews its own draft
  against the frozen requirement list (R01/R02/R04/R07/R08/R09/R10 as
  prose) with a pinned review prompt (to be written as
  `evaluation/review-prompt.md`, versioned like the draft prompt).
  Output is a violation list, not a verdict. A "detection" is a listed
  violation whose requirement and recommendation match the case's
  `violatedRequirement`. This is a proxy, recorded as such: A has no
  checker by construction, and the judge run measures the generator's
  self-review ability, not a deployed gate. Judge model: same generator
  by default; an independent-model judge is a variant, not the main
  measurement (open decision §6).
- **Arm B — Python linter.** A plain-Python implementation of the same
  R-checks over the same IR JSON: duplicate ids (R01), unanswered
  questions (R02), empty intervention (R04), GRADE exception presence
  (R07), registry membership (R08), same-topic opposite-direction
  conflict (R09), answer-status coverage (R10). No Lean, no proofs.
  To be written as `evaluation/linter.py` (new artifact; the linter
  does not exist yet). B runs on the IR directly, like D — the B-vs-D
  comparison is "same spec, proved vs unproved checker", not "free text
  vs structured".
- **Arm C — free text + extractor v0 + importer + Lean.** Input is free
  text only. For benchmark cases the free text is produced by a fixed,
  deterministic IR→text rendering (template to be written; the
  rendering is part of the arm, not of the case). Extraction via
  `cpg_extract.py`, import via `JsonImport`, verdict via `verify`.
  Import errors and `pending` verdicts are recorded as outcomes, not
  hidden: an import error means the arm produced no verdict for that
  case, and counts as a miss for detection and as a non-pass for
  false-alarm purposes (see §5).
- **Arm D — structured + Lean.** `guideline.json` / benchmark case JSON
  straight into `JsonImport` + `verify` (the existing
  `evaluation/json-roundtrip.lean` / `benchmarks/run_benchmark.py`
  path). Deterministic text generation from verified IR is out of the
  MVP measurement scope — D's measured output is the verdict, and the
  text-generation step is recorded as unbuilt, not assumed.

## 4. Case sets

- **S1 — formal-model set (17 cases, 005-G).** The ANTITHESIS
  benchmark: 1 control (`normal`, pass), 8 detected violations
  (R01/R02/R04/R07×2/R08/R09×2 — one `pending:R07`), 1 pass-by-design
  (`r09-priority-resolves`), 5 recorded limits (undetected by design:
  population-widened, evidence-swapped, certainty-inflated,
  direction-flipped, meaningless-exception), 2 import-errors
  (unknown direction / unknown condition variable). All four arms run
  S1. The 5 limits are expected to pass in **every** arm — they are
  spec gaps, and an arm that "detects" one has either changed the spec
  or is measuring something else; that outcome would be reported as a
  spec question, not a win.
- **S2 — free-text set.** The day10-v1 draft (5 recommendations) plus
  free-text renderings of the S1 cases (same rendering as arm C uses).
  Arms A and C run S2 natively; B and D run it only after extraction
  (i.e. as C does) — B/D on raw free text is undefined.
- **S3 — held-out set (not yet built).** Fresh violation cases from the
  SPEC §7 mutation list (DOI swapped to a real but unrelated paper, age
  condition deleted, negation replaced by double negation, conflicting
  recommendation added, contraindication moved to a footnote, summary
  and body directions reversed, synonyms hiding a same-topic conflict).
  Target: grow S1 toward the SPEC §8 success-criteria scale (30 normal
  + 100 violation cases). Holder and generation seed are open
  (§6): the set must be unseen by the lane running the experiment, or
  it is not held out.

## 5. Metrics (targets from SPEC §8)

Per arm, per case set:

| Metric | Definition | Target |
|---|---|---|
| Detection rate (formal model, S1 detected subset) | detected violations / 8 | 100% (B, D); measured (A, C) |
| Detection rate (free text, S2) | detected violations / violations present | ≥ 90% (C target) |
| False rejection | normal/control cases rejected / normal cases | 0 |
| Field-level F1 (extractor, arm C) | per-field vs frozen IR | ≥ 0.90 |
| Unknown rate (arm C) | fields `unknown` / fields total | reported (v0 baseline: 40/40 on free text) |
| Verdict coverage | cases with a verdict / cases run (import errors excluded from the numerator) | reported |
| Verification time | checker runtime per small draft, CPU, excl. Lean build and NLP model loading | < 1 s |
| Revisions to pass | LLM self-correction rounds needed for a failing draft to pass | reported |
| New violations introduced by revision | violations appearing in a revision that were absent before | reported |

Repeatability: same environment, same pinned versions → 100% identical
results; every run logs exit codes, not just verdicts.

## 6. Baselines already measured (do not re-measure silently)

| Measurement | Result | Source |
|---|---|---|
| Arm D round-trip (controlled draft) | `imported == mvpGuideline` true; 5 recs, 0 unknown fields; `verify` agrees on both | `evaluation/json-roundtrip.lean`, Day 8–9 |
| Arm C v0 on day10-v1 free text | 0/5 recommendations, 0/40 fields; import error before `verify` | `evaluation/day10-freetext-check.md` |
| 005-G benchmark (arm D path) | 17 cases, 17 matched, 0 mismatched; 8 detected violations, 1 control pass, 1 pass-by-design, 5 limits (undetected by design), 2 import-errors (rejected loudly) | `benchmarks/run_benchmark.py`, Day 11–12 |
| `lake build` at HEAD | exit 0 (Lean 4.36.0); benchmark re-run this patrol: 17/17 matched, exit 0 | this run, 2026-12-13 07:06 JST |
| **Arm B linter (this run)** | `evaluation/linter.py` built (same R01/R02/R04/R07/R08/R09/R10 in plain Python, Lean semantics authoritative on disagreement). S1: **17/17 matched, 0 mismatched**; detected 8/8, control pass, pass-by-design pass, 5 limits pass, 2 import-errors. Runtime 0.2 s for all 17 cases (vs ~25 s for the Lean runner). **First data point for the pre-registered prediction B ≈ D: on S1 they agree on all 17 cases.** | `evaluation/linter.py --benchmark`, 2026-12-13 07:2x JST |
| **Arm C rendering + extraction (this run)** | `evaluation/ir_to_text.py` v1 built (deterministic: identical SHA-256 on re-run). All 17 S1 cases rendered to `evaluation/rendered/*.md`. Extractor v0 on the renderings: **0 real recommendations extracted in every case** (only the spurious `Overview` heading block, 10 unknown entries each) — same failure mode as day10-v1. Lean import of the extracted JSON fails at import (exit 1, `unparseable condition expression recorded by extractor: missing required field`), so **arm C produces no verdict for any S1 case: detection 0/8, verdict coverage 0/17** (all counted as misses, per §5 — not hidden). Field F1 = 0. | `evaluation/ir_to_text.py`, `evaluation/results/arm-c/*.extracted.json`, 2026-12-13 07:2x JST |
| **Arm A prompt (this run)** | `evaluation/review-prompt.md` v1 pinned (frozen requirements as prose, violation-list output, no verdict). **Run 2026-12-13 07:3x JST** — S1: 7/7 violation cases detected, r07-strong-unknown correctly reported as unknown, 0 false alarms; S2 day10-v1: clean, agreeing with manual read. Raw outputs `evaluation/results/arm-a/`, scorer `evaluation/score_arm_a.py`, full tables in `evaluation/comparison-experiment-results.md`. Single run per case; variance unmeasured. | `evaluation/review-prompt.md`, `evaluation/results/arm-a/RUN.md`, 2026-12-13 07:3x JST |
| **Arm C v1 — extractor v1 (prose mode) (2026-12-13, this patrol)** | `extractor/cpg_extract.py --prose` parses the `ir_to_text.py` v1 rendering (headings + prose sentences + condition prose; sentence splitting; direction-prefix rule); 25 unit tests OK incl. full S1 round-trip. Runner `evaluation/run_arm_c.py`: S1 **17/17 verdicts match expected, detection 8/8, field F1 0.999** (1265/1266; only the age99 population field differs, by design), verdict coverage 15/17 + 2 import-errors (same as D). On day10-v1 genuine free text: 5/5 recs, field F1 0.764 (55/72), 7 unknown entries (5 population + 2 appliesWhen), import error before `verify` (unknown population). The C-vs-D gap on the template rendering is closed; the remaining gap is prose variation on untemplated text. Full tables in `evaluation/comparison-experiment-results.md` (Arm C v1 sections). | `extractor/cpg_extract.py`, `evaluation/run_arm_c.py`, `evaluation/results/arm-c-v1/`, 2026-12-13 07:5x JST |

## 7. Open decisions (for the thread, not decided here)

1. **Arm A judge:** same generator model, or an independent judge
   model? Same-generator is the default; independent-judge is a
   variant run.
2. **S3 holder:** who holds the held-out set and its seed? Proposal:
   a non-lane-1 admin (duet or dot) holds it, or it is generated fresh
   at run time from a seed the lane never sees. Until decided, S3 does
   not exist and S1+S2 are the experiment.
3. **Arm B linter scope:** the §3 definition (same R-checks in Python)
   is proposed here; if the thread prefers a "generic" off-the-shelf
   linter instead, B measures that instead and the B-vs-D comparison
   changes meaning — record the choice before running.
4. **S2 mutation list:** which SPEC §7 mutations get free-text variants
   first (proposal: age-condition deletion, negation→double negation,
   summary/body direction reversal — the three that most stress
   extraction).

## 8. Pre-registered expectations (falsifiable)

- B ≈ D detection on S1 (same spec, different checker technology).
- C < D on S1, with the gap attributable to extraction loss (field
  F1) and import errors, not to `verify`.
- A lowest and most variable; A detects the blatant cases (duplicate
  id, missing reference) and misses the structural ones (R09
  same-topic conflict, R07 exception-presence logic).
- The 5 limits pass in all arms. If any arm flags one, stop and report
  it as a spec question before counting it.
- Revision rounds reduce violations but introduce new ones sometimes;
  count both.

## 9. Run checklist (Day 13–14)

1. Build `evaluation/linter.py` (arm B) + `evaluation/review-prompt.md`
   (arm A) + IR→text rendering (arm C input); pin versions.
   **Done 2026-12-13 07:2x JST (t/27 seq 23):** `linter.py`,
   `review-prompt.md` v1, `ir_to_text.py` v1 all built; S1 rendered to
   `evaluation/rendered/` and extracted to
   `evaluation/results/arm-c/`. B = 17/17 on S1; C = 0 verdicts on S1
   (extraction loss, see §6). A not yet run.
2. Run S1 through all four arms; record the §5 table.
   **Done 2026-12-13 07:3x JST:** A 7/7 (+1 correctly-unknown, 0 false
   alarms), B 8/8, C 0/8 (no verdicts), D 8/8; full tables in
   `evaluation/comparison-experiment-results.md`.
3. Run S2 through A and C; record field F1 and unknown rate.
   **Done 2026-12-13 07:3x JST:** A on day10-v1 clean (agrees with
   manual read); C on day10-v1 0/5 recs, F1 0, unknown 40/40 (Day 10
   check). S1 renderings as S2 = same as S1 arm A / arm C runs.
4. If S3 is decided and held, run it blind through all arms.
5. Write `evaluation/comparison-experiment-results.md` with the tables,
   exit codes, and the revision-round measurements; post the summary to
   t/27. No frozen-source or draft edits to fit any arm.
   **Results file written 2026-12-13 07:3x JST; revision-round
   measurements: first data point 2026-12-13 ~08:1x JST** (2 cases,
   1 round each to pass, 0 new violations —
   `evaluation/results/revision-rounds/RUN.md`); blind revision round
   still open.
