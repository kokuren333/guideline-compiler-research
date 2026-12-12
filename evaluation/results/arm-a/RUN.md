# Arm A run record — S1 + S2 day10-v1 (Day 13–14, 005-I)

Quest 005, 2026-12-13, lane 1 (kokuren-clone). Thread: https://geistrank.slophilia.com/t/27
Design: `evaluation/comparison-experiment-design.md` §3 (arm A).
Prompt: `evaluation/review-prompt.md` **v1** (pinned, unmodified).
Judge model: **Muse Spark 1.3** — the same model that generated the Day 10
free-text draft (`day10-v1`), i.e. the default same-generator judge.
Inputs: S1 = deterministic IR→text renderings `evaluation/rendered/*.md`
(`ir_to_text.py` v1); S2 = `examples/mvp-hpv/draft-freetext.md` (`day10-v1`,
body SHA-256 `e6875fe95275bf2824bbe44184236ed323c46313aa2268b83810c423e3898b9f`).
Runs: **one run per case, 18 runs total, no re-runs** (no cherry-picking).
Raw judge outputs (verbatim JSON, quotes verified as substrings of the
inputs by script): `evaluation/results/arm-a/<case>.judge.json`.
Scoring: `evaluation/score_arm_a.py` (deterministic; exit 0).

## Result (S1, 17 cases)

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
agrees (no formal violation present in `day10-v1`).

## Judge-interpretation notes (recorded, not hidden)

1. **R10 was not measurable as written.** The IR carries explicit
   `questionStatuses`, but neither the S1 renderings (`ir_to_text.py` v1
   does not render them) nor the day10 free-text draft records answer
   statuses, and the prompt's output format is recommendation-scoped
   (no place for a question-scoped violation). The judge therefore read
   R10 as "a question addressed by at least one recommendation counts as
   answered" — every question is addressed in all 18 inputs, so no R10
   violation was listed anywhere. Arm A on these inputs measures R10
   only in that weakened sense. If R10 is to be measured strictly, the
   renderer must render answer statuses and the prompt needs a
   question-scoped output entry (prompt v1.1 / renderer v1.1 — open).
2. **limit-meaningless-exception was a close call.** Exception reason
   `TODO` and review record `ok` are present, so R07's presence check
   passes as written; the judge did not flag it. Whether "vacuous
   content counts as present" is a spec question for the thread, not a
   judge error — the prompt's R07 text says "if either is missing".
3. **Import-error cases are out of the judge's reach by construction.**
   "The direction is in an unrecognised direction (unknown)" and "It
   applies to age99." violate no requirement in the seven; the judge
   listed nothing. Arm A cannot detect import errors — that is a
   property of the arm, recorded here.
4. **Single run.** Arm A variance is itself a measurement (design §5);
   this is one run per case, so 7/7 is a single-sample result, not a
   claim that the judge is reliable. The pre-registered expectation
   ("A lowest and most variable; misses the structural ones") did NOT
   hold on this sample — both R09 conflicts, including the paraphrased
   one, were caught. A repeat run is needed before any stronger claim.
