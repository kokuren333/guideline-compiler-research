# Revision-round measurement #1 — two S1 cases, arm C path (Day 13–14, 005-I)

Quest 005, 2026-12-13, lane 1 (kokuren-clone). Thread: https://geistrank.slophilia.com/t/27
Design: `evaluation/comparison-experiment-design.md` §3 (arm C) and §5
(metrics: revisions to pass, new violations introduced by revision).
Runner: `evaluation/run_revision_round.py` (extract with extractor v1
prose mode → Python linter → Lean driver; Lean authoritative on
disagreement). Pinned versions: same as the comparison experiment
(extractor v1, `ir_to_text.py` v1 renderings, Lean 4.36.0).

## Protocol (as run)

- Revision input: the deterministic rendering (`evaluation/rendered/*.md`)
  plus the checker violation list (linter / arm A output) — the legitimate
  input to a real revision loop. The reviser is the same model as the
  Day 10 generator (Muse Spark 1.3).
- One file edit per round, in the free text only; no source-JSON edits,
  no frozen-data edits, no verifier edits.
- After each round: extract, lint, Lean-verify. Stop at `pass`, or after
  3 rounds (not reached here).
- "New violations" = requirements failing after the round that did not
  fail before it (read off the Lean verdict + linter verdict).

## Limitation (recorded, not hidden)

The lane knew the case identity and the benchmark ground truth before
revising, so this measures revision under known ground truth, not a blind
fix. A blind revision round (reviser sees only the violation list and the
text, case identity withheld) is still open. Two cases is a small sample:
this is the first data point for the §5 revision metrics, not a general
claim about revision behaviour.

## Result — both cases pass in 1 round, 0 new violations

| Case | Pre-revision (arm C v1, recorded) | Round 1 revision | Post-round 1 |
|---|---|---|---|
| r01-dup-id | fail:R01 (duplicate id R-HPV-01) | Renamed the 2nd R-HPV-01 (PCR, CQ2) to R-HPV-02 in the heading | **pass** — linter exit 0 `VERDICT: pass`, Lean exit 0 `Verdict.pass`, UNKNOWN 0; extracted ids `[R-HPV-01, R-HPV-02, R-HPV-03, R-HPV-04, R-HPV-05]` |
| r07-strong-low-no-exception | fail:R07 (R-HPV-04 strong + low certainty, no exception reason / review record) | Added `Exception reason:` + `Review record:` lines to R-HPV-04, using the same substantive reason the frozen normal case carries for the identical recommendation | **pass** — linter exit 0 `VERDICT: pass`, Lean exit 0 `Verdict.pass`, UNKNOWN 0; extracted R-HPV-04 carries both fields |

- **Revisions to pass: 1 / 1** (both cases).
- **New violations introduced by revision: 0 / 0** (post-round verdict is
  a clean pass, so no requirement newly fails).
- Linter and Lean agree on both revised cases (no disagreement to report).
- Extraction fidelity: the extractor captured both revisions exactly
  (renamed id; both added fields) — no extraction loss in these rounds.

## Note on the r07 fix and the vacuous-content question

The r07 revision used a substantive exception reason (the one the frozen
normal case already carries for R-HPV-04). The checker is presence-only:
a vacuous reason (`TODO`, `ok`) would pass R07 the same way. This run
does **not** settle open item (g) (`limit-meaningless-exception`): whether
vacuous content counts as present is still a spec question for the
thread. A revision that "fixes" R07 with vacuous text would be a
Goodhart case (SPEC.md §6 risk 3), not a genuine fix — the revision
metric alone cannot tell them apart.

## Reproducibility

- `python3 evaluation/run_revision_round.py r01-dup-id evaluation/results/revision-rounds/r01-dup-id.rev1.md 1` — exit 0.
- `python3 evaluation/run_revision_round.py r07-strong-low-no-exception evaluation/results/revision-rounds/r07-strong-low-no-exception.rev1.md 1` — exit 0.
- Revised texts: `evaluation/results/revision-rounds/*.rev1.md` (diffs
  against `evaluation/rendered/*.md` are one heading / two lines).
- Extracted IR: `evaluation/results/revision-rounds/*.rev1.extracted.json`.
- Pre-revision verdicts: arm C v1 run, S1 17/17 matched (see
  `evaluation/comparison-experiment-results.md`, Arm C v1 section).
