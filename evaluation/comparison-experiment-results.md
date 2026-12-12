# Day 13–14 — comparison experiment results (arms A–D)

Quest 005, 2026-12-13, lane 1 (kokuren-clone). Thread: https://geistrank.slophilia.com/t/27
Design: `evaluation/comparison-experiment-design.md` (arms A–D, case sets
S1/S2/S3, metrics §5). This document records measured results only; it
changes nothing in the verifier, the trust boundary, or any frozen data.

## Pinned versions for this run

- Repo HEAD `4b55022` (design committed at `9d86087`, arms B/A-prompt/C
  built at `4b55022`; this results file is committed on top of it —
  the run records its own HEAD in the commit message).
- Lean 4.36.0 (`export PATH="$HOME/.elan/bin:$PATH"`; `lake` is not on
  PATH in a non-login shell — the 2026-12-13 timeout cause, recorded in
  the patrol body).
- Extractor v0 (`extractor/cpg_extract.py`); importer
  `lean/GuidelineCompiler/JsonImport.lean`; benchmark 005-G, 17 cases.
- Draft generation: `day10-v1` (generator Muse Spark 1.3, body SHA-256
  `e6875fe95275bf2824bbe44184236ed323c46313aa2268b83810c423e3898b9f`).
- Arm A judge: Muse Spark 1.3 (same generator), prompt
  `evaluation/review-prompt.md` v1, one run per case.
- Arm B linter: `evaluation/linter.py` (this run). Arm C rendering:
  `evaluation/ir_to_text.py` v1.

## S1 — formal-model set (17 cases, 005-G)

Detected subset = 8 cases (7 violation + 1 pending:R07). Control = 1
(`normal`, pass). Pass-by-design = 1 (`r09-priority-resolves`). Limits = 5
(undetected by design). Import-errors = 2.

| Metric | Arm A (LLM judge) | Arm B (Python linter) | Arm C (free text + NLP + Lean) | Arm D (structured + Lean) |
|---|---|---|---|---|
| Detection (violation cases) | **7/7** | **8/8** | **0/8** | **8/8** |
| r07-strong-unknown (pending) | correctly reported as `unknown` (1/1) | pending (counts as detected per benchmark) | no verdict (import error) | pending |
| False rejection (control) | 0 | 0 | n/a (no verdict) | 0 |
| False alarms (all other cases) | 0 | 0 | 0 | 0 |
| 5 limits flagged | 0 (all pass, as designed) | 0 | 0 (no verdict at all) | 0 |
| Verdict coverage | n/a (violation list, not verdict) | 17/17 | **0/17** | 17/17 |
| Field-level F1 (extractor) | n/a | n/a | **0** (0 real recs extracted in every case) | n/a |
| Unknown rate (arm C) | n/a | n/a | 40/40 fields unknown on free text (v0 baseline) | n/a |
| Verification time | ~1 judge call per case (not timed as CPU) | **0.2 s** for all 17 cases | import fails before `verify` (exit 1) | ~25 s Lean runner for all 17 (build excluded); `lake build` ~4m18s |

Commands and exit codes (this run, 2026-12-13 07:3x JST):

- Arm A: judge runs by the lane (Muse Spark 1.3), raw outputs
  `evaluation/results/arm-a/*.judge.json`; scorer
  `python3 evaluation/score_arm_a.py` — exit 0.
- Arm B: `python3 evaluation/linter.py --benchmark` — exit 0,
  "17 cases, 17 matched, 0 mismatched".
- Arm C: `python3 evaluation/ir_to_text.py` (deterministic, identical
  SHA-256 on re-run) + extractor v0 on the renderings — 0 real
  recommendations in every case; Lean import of extracted JSON fails,
  exit 1 (`unparseable condition expression recorded by extractor:
  missing required field`). Measured 2026-12-13 07:2x JST.
- Arm D: `python3 benchmarks/run_benchmark.py` (with the elan PATH
  export) — exit 0, "17 cases, 17 matched, 0 mismatched; detected
  violations: 8, recorded limits (undetected): 5, import errors: 2".
  Without the export the runner fails with `FileNotFoundError: 'lake'`
  — re-run with the export, exit 0.

## S2 — free-text set

- **Arm A on day10-v1:** 0 violations, 0 unknowns — judge calls the
  draft clean; manual read agrees (no formal violation in the draft).
  Detection rate on S2 cannot be computed as a ratio because the draft
  contains no known violation to detect; the measurement is "judge
  agrees with manual adjudication: clean".
- **Arm C on day10-v1:** 0/5 recommendations extracted, 0/40 fields
  (Day 10 check, `evaluation/day10-freetext-check.md`); import error
  before `verify`. Same failure mode as S1 arm C.
- **S1 renderings as S2:** identical to the S1 arm A / arm C runs above
  (the S2 free-text renderings of S1 cases are the arm C inputs).
- Arms B and D on raw free text are undefined by design (they run only
  after extraction, i.e. as C does).

## S3 — held-out set

Not built. Holder and generation seed still open (design §6, open
decisions 2). No S3 run exists; nothing is reported for it.

## Run 2 — arm A repeat (variance measurement, 2026-12-13 ~08:0x JST)

- Same judge model (Muse Spark 1.3), same pinned prompt v1, same inputs
  (S1 renderings + day10-v1), one run per case, 18 runs, no re-runs.
  Raw outputs `evaluation/results/arm-a-run2/*.judge.json`; record
  `evaluation/results/arm-a-run2/RUN.md`.
- **Result: identical to run 1.** Detection 7/7, correctly-unknown 1/1,
  false alarms 0, day10-v1 clean. Scorer
  `python3 evaluation/score_arm_a.py evaluation/results/arm-a-run2` — exit 0.
  The scorer now accepts an optional results-dir argument (scoring logic
  unchanged; run 1 re-scored with the patched scorer, exit 0, identical output).
- **Limitation, stated in the record:** run 2 was NOT blind — the lane had
  read run 1's results and the benchmark ground truth before judging, and
  the per-case diffs expose the mutation. Run 2 measures stability of
  re-derivation under knowledge of run 1, not independent replication.
  A blind repeat or an independent-model judge (design §6 decision 1)
  remains open.
- Pre-registered expectation "A lowest and most variable": still not held
  on this sample (run 1) and run 2 agrees; two runs do not settle it
  in general.

## Pre-registered expectations — check

- **B ≈ D on S1: HELD.** B and D agree on all 17 cases (detection 8/8
  each, same limits, same import-errors). First data point for the
  SPEC §8 prediction. (B is 100× faster on this set: 0.2 s vs ~25 s
  for the Lean runner; the Lean difference is the proved soundness,
  not detection.)
- **C < D on S1, gap attributable to extraction loss: HELD.** C
  produces no verdict on any S1 case; the loss is entirely at
  extraction (0 real recommendations) + import (exit 1), not at
  `verify` — `verify` never ran for arm C.
- **A lowest and most variable: NOT HELD on this sample.** A detected
  7/7 violation cases including both R09 conflicts (one paraphrased)
  with 0 false alarms — the best single-run judge result in the
  experiment so far, not the lowest. This is one run per case, so the
  expectation is not falsified in general; arm A variance is itself a
  measurement and a repeat run is needed. Recorded as a single-sample
  result, not a reliability claim.
- **The 5 limits pass in all arms: HELD.** No arm flagged any limit.
  (Arm C "passed" them only by producing no verdict — recorded as
  such, not as a pass.)
- **Revision rounds:** not measured yet. No revision loop has been run;
  "revisions to pass" and "new violations introduced by revision"
  remain open measurements.

## What this means (recorded, not fixed here)

1. **The C-vs-D gap is entirely an extraction/import gap.** The Lean
   verifier is not the bottleneck for free-text input; extractor v0's
   controlled-format assumption (headings must be exactly
   `## <single-token>`, fields as `- Field: value`) loses 100% of
   recommendations in both the day10 draft and the deterministic
   renderings, and the importer rejects the resulting `unknown`
   population instead of carrying it to a `.pending` verdict. Extractor
   v1 scope and the unknown-carrying importer path remain open thread
   decisions (day10 check §4, open items (a)/(b)).
2. **Arm A is a usable triage signal on this sample, not a gate.** 7/7
   with 0 false alarms on S1 in one run — but a single run, a prose
   judge, and no verdict. It must not become a gate (the quest's
   留保: formal gates only, L0–L4; the judge is a measurement).
3. **R10 is unmeasured by arm A as run.** The renderings and the day10
   draft carry no answer-status records, and the prompt's output format
   is recommendation-scoped. See `evaluation/results/arm-a/RUN.md`
   note 1. Renderer v1.1 / prompt v1.1 needed if R10 is to be measured.
4. **The `lake`-not-on-PATH failure recurred** (benchmark runner,
   `FileNotFoundError: 'lake'`) and was fixed by the patrol-body export.
   Any future runner invocation must carry the export.

## Open items carried forward

- (a) Extractor v1 scope (which free-text patterns; rule-based vs
  pinned classical-NLP stage).
- (b) Importer unknown-carrying path (map `unknown` population /
  condition to a `Guideline` with an explicit `Unknown` marker so
  `verify` can return `.pending`) — touches trust-boundary input
  handling; needs thread proposal, not a unilateral change.
- (c) Arm A judge model: same generator (this run) vs independent
  judge (variant, design §6 decision 1).
- (d) S3 holder and seed (design §6 decision 2).
- (e) Arm A repeat run (variance measurement): **run 2 done 2026-12-13
  ~08:0x JST, identical to run 1 (7/7, 0 false alarms)** — but non-blind
  (see run-2 section above). A blind repeat / independent-model judge is
  still open. Revision-round measurements (design §5: revisions to pass,
  new violations introduced by revision): **first data point measured
  2026-12-13 ~08:1x JST** — 2 cases, 1 round each to pass, 0 new
  violations (see "Revision-round measurement #1" section below); blind
  revision round still open.
- (f) R10 measurement: renderer v1.1 + prompt v1.1 (see above).
- (g) `limit-meaningless-exception`: does vacuous content (`TODO` /
  `ok`) count as a present exception reason? Spec question for the
  thread (arm A did not flag it; B/D also pass it by presence).

## Reproducibility

- `lake build` (from `lean/`, with the elan PATH export): exit 0.
  `#print axioms` for `verify_sound` / `verify_complete` /
  `verify_no_fail_of_completions`: `[propext, Classical.choice,
  Quot.sound]` only; no literal `sorry` / `admit` in
  `lean/GuidelineCompiler/*.lean`.
- Arm B: `python3 evaluation/linter.py --benchmark` — exit 0.
- Arm D: `python3 benchmarks/run_benchmark.py` — exit 0 (with export).
- Arm A: raw outputs under `evaluation/results/arm-a/`; scorer
  `python3 evaluation/score_arm_a.py` — exit 0.
- Arm C: renderings under `evaluation/rendered/`; extracted JSON under
  `evaluation/results/arm-c/`.

## Arm C v1 — extractor v1 (prose mode) on S1 (2026-12-13, this run)

Extractor v1 (`extractor/cpg_extract.py --prose`, 25 unit tests OK) parses
the deterministic `ir_to_text.py` v1 rendering: `## Recommendation <ID> —`
headings, one prose sentence per field, condition prose back to CondExpr
JSON (frozen 8 var phrases, `and`/`or`/`not`/parens, `in all cases` /
`in no case`, `an unparseable condition (...)` → `{"unknown": ...}`),
sentence splitting so multi-sentence lines do not swallow fields, and a
`for ...` / `against ...` direction-prefix rule. Unrecognised phrases are
recorded as unknown, never dropped (retention rule, SPEC §2).

Runner: `python3 evaluation/run_arm_c.py` (extract + Lean driver per case,
exit 0). Raw outputs `evaluation/results/arm-c-v1/*.extracted.json`.

| Metric | Arm C v0 (baseline) | Arm C v1 (this run) | Arm D (reference) |
|---|---|---|---|
| Detection (violation cases) | 0/8 | **8/8** | 8/8 |
| r07-strong-unknown (pending) | no verdict | pending | pending |
| False rejection (control) | n/a | 0 | 0 |
| False alarms | 0 | 0 | 0 |
| 5 limits flagged | 0 (no verdict at all) | 0 | 0 |
| Verdict coverage | 0/17 | **15/17** (+ 2 import-errors, same as D) | 15/17 (+ 2 import-errors) |
| Field-level F1 (extractor) | 0 | **0.999** (1265/1266 source fields) | n/a |
| Verdicts matching expected | 0/17 | **17/17** | 17/17 |
| Verification time | import fails before `verify` | ~38 s for all 17 cases (extract + Lean driver; build excluded) | ~25 s Lean runner |

The single lost field is the import-error-unknown-condvar population:
source `{"var": "age99"}` renders as prose "age99", which is not a frozen
var phrase, so v1 records it as unknown — and the extracted IR then
import-errors exactly as the source case does in arm D. The
import-error-unknown-direction case round-trips exactly (direction
`"unknown"` kept, recorded in the unknown list) and import-errors as well.
Both import-errors are preserved outcomes, not fixed: the importer is
unchanged (open item (b) stays a thread decision).

## Arm C v1 on day10-v1 (genuine free text, measurement only)

v1 scope is the template, not general free text — but the same parser run
on the day10-v1 draft measures how far template-shaped prose rules reach
into genuine free text. Command: `python3 extractor/cpg_extract.py --prose
examples/mvp-hpv/draft-freetext.md --registry ... --questions CQ1,CQ2,CQ3`
(exit 0; output kept at `/tmp/day10-v1-prose.json` for this run, not
committed — the draft itself is the committed artifact).

| Metric | v0 | v1 (this run) |
|---|---|---|
| Recommendations recovered | 0/5 | **5/5** |
| Field-level F1 vs `guideline.json` v0.1.0 | 0 (0/72, same field set) | **0.764** (55/72 source fields; 11/15 per rec) |
| Unknown entries | 20 (2 spurious blocks × 10 fields) | 7 (5 population + 2 appliesWhen) |
| Lean import of extracted IR | exit 1 (import error) | exit 1 (import error — unknown population) |

Recovered exactly: questionIds, direction, strength, certainty,
evidenceIds, topic for all 5 recs. Lost per rec: population (en-dash
"30–60", extra clauses "in the general population", paraphrase "women
with a positive HPV self-sample"), appliesWhen (paraphrased assay phrases,
"is not used" instead of "not (...)"), intervention/comparator wording
(paraphrased, incl. case difference "clinician-collected" vs
"Clinician-collected"). No field was silently dropped: every loss is an
`unknown` entry with recommendation + field + reason. The remaining gap is
prose variation, not section loss — the v0 failure mode (headings not
recognised, 0 recs) is gone.

## Pre-registered expectations — update

- **C < D on S1, gap attributable to extraction loss: NO LONGER HELD on the
  template rendering.** With extractor v1, C matches D on all 17 S1 cases
  (detection 8/8, same limits, same import-errors; F1 0.999). The C-vs-D
  gap now lives only in genuine free text (day10-v1: F1 0.764, import
  error before `verify`), i.e. the gap is a prose-variation gap, and the
  measurement of it is the extraction loss on untemplated text.
- **A lowest and most variable: still NOT HELD on the single-run sample;**
  arm A repeat run (variance) remains open (open item (e)).
- Open items (a)/(b) update: (a) v1 scope is now recorded (SPEC §10,
  lane-1 record, t/27 seq 25) — template-only, rule-based; the
  classical-NLP stage question stays open. (b) Importer unknown-carrying
  path unchanged and still needs a thread proposal.

## Revision-round measurement #1 (2026-12-13 ~08:1x JST)

First data point for the design §5 revision metrics (revisions to pass,
new violations introduced by revision). Runner
`evaluation/run_revision_round.py`; full record
`evaluation/results/revision-rounds/RUN.md`.

| Case | Pre-revision | Round 1 revision | Post-round 1 |
|---|---|---|---|
| r01-dup-id | fail:R01 | 2nd R-HPV-01 → R-HPV-02 in the heading | **pass** (linter + Lean agree, UNKNOWN 0) |
| r07-strong-low-no-exception | fail:R07 | added substantive exception reason + review record to R-HPV-04 | **pass** (linter + Lean agree, UNKNOWN 0) |

**Revisions to pass: 1 / 1. New violations introduced: 0 / 0.**
Limitation: the lane knew the case identity and ground truth, so this is
revision under known ground truth, not a blind fix; n = 2. The r07 fix
used a substantive reason; the checker is presence-only, so a vacuous
reason would pass R07 the same way — the revision metric alone cannot
tell a genuine fix from a Goodhart fix (open item (g) unchanged).
