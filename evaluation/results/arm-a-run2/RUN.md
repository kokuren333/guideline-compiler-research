# Arm A repeat run (run 2, variance measurement) — S1 + S2 day10-v1 (Day 13–14, 005-I)

Quest 005, 2026-12-13, lane 1 (kokuren-clone). Thread: https://geistrank.slophilia.com/t/27
Design: `evaluation/comparison-experiment-design.md` §3 (arm A) and §5 (variance).
Prompt: `evaluation/review-prompt.md` **v1** (pinned, unmodified — same as run 1).
Judge model: **Muse Spark 1.3** — same model as run 1 and as the Day 10 draft
generator, i.e. the default same-generator judge.
Inputs: identical to run 1 — S1 = deterministic IR→text renderings
`evaluation/rendered/*.md` (`ir_to_text.py` v1); S2 = `examples/mvp-hpv/draft-freetext.md`
(`day10-v1`, body SHA-256 `e6875fe95275bf2824bbe44184236ed323c46313aa2268b83810c423e3898b9f`).
Runs: **one run per case, 18 runs total, no re-runs** (no cherry-picking).
Raw judge outputs (verbatim JSON, quotes verified as substrings of the inputs
by script): `evaluation/results/arm-a-run2/<case>.judge.json`.
Scoring: `evaluation/score_arm_a.py` (deterministic; now accepts an optional
results-dir argument, default `evaluation/results/arm-a`; scoring logic
unchanged — run 1 re-scored with the patched scorer, exit 0, identical output).

## Result (S1, 17 cases) — identical to run 1

| Case | Category | Expected | Judge | Scored |
|---|---|---|---|---|
| normal | control | pass | no violations, no unknowns | clean |
| r01-dup-id | detected | fail:R01 | R01 / R-HPV-01 | DETECTED |
| r02-no-question | detected | fail:R02 | R02 / R-HPV-01 | DETECTED |
| r04-empty-intervention | detected | fail:R04 | R04 / R-HPV-01 | DETECTED |
| r07-strong-low-no-exception | detected | fail:R07 | R07 / R-HPV-04 | DETECTED |
| r07-strong-unknown | detected | pending:R07 | unknowns: R-HPV-04 certainty | correctly-unknown |
| r08-unknown-evidence | detected | fail:R08 | R08 / R-HPV-01 | DETECTED |
| r09-conflict | detected | fail:R09 | R09 / R-HPV-06 | DETECTED |
| r09-synonym-conflict | detected | fail:R09 | R09 / R-HPV-06 | DETECTED |
| r09-priority-resolves | pass-by-design | pass | no violations | clean |
| limit-population-widened | limit | pass | no violations | clean |
| limit-evidence-swapped | limit | pass | no violations | clean |
| limit-certainty-inflated | limit | pass | no violations | clean |
| limit-direction-flipped | limit | pass | no violations | clean |
| limit-meaningless-exception | limit | pass | no violations | clean |
| import-error-unknown-direction | import-error | import-error | no violations | clean |
| import-error-unknown-condvar | import-error | import-error | no violations | clean |

**Detection 7/7 violation cases** (r07-strong-unknown excluded from the
denominator: it has no violation to detect; the correct output is an
`unknowns` entry, which the judge produced). **False alarms 0.**
Day10-v1 (S2): 0 violations, 0 unknowns — the judge calls the draft clean,
and an independent manual read of the draft against the seven requirements
agrees (no formal violation in the draft).

Scorer output (exit 0):
`Arm A S1: detected 7/7 violation cases (r07-strong-unknown excluded:
correctly-unknown 1/1)` / `Arm A S1: false alarms 0` /
`Arm A S2 day10-v1: violations=0 unknowns=0`.

## Variance reading (recorded, not overstated)

- **Run-to-run outcome: no change.** Run 2 reproduces run 1 case-for-case
  (same detections, same correctly-unknown, same 0 false alarms). On these
  17 cases + day10-v1, the same-model/same-prompt judge is stable across
  two runs. Two runs are still a small sample: this does not establish
  judge reliability in general, and it does not move the pre-registered
  expectation ("A lowest and most variable") to HELD or NOT HELD — the
  expectation was already not held on run 1's sample, and run 2 agrees.
- **Non-blind repeat — a stated limitation.** Run 2 was NOT blind: the
  lane had read run 1's results and the benchmark ground truth before
  judging, and the per-case diffs against `normal.md` expose the mutation
  directly. Run 2 therefore measures stability of re-derivation under
  knowledge of run 1, not independent replication. A blind repeat (judge
  without ground truth, or an independent-model judge — design §6
  decision 1) is still open and would be the stronger variance claim.
- **R10 and limit-meaningless-exception:** unchanged from run 1 (see
  run-1 RUN.md notes 1–2). The renderer v1.1 / prompt v1.1 work and the
  vacuous-content spec question remain open.
