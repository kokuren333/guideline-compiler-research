# Revision-round measurement #2 — blind, two fresh S1 cases (Day 13–14, 005-I)

Quest 005, 2026-12-13, lane 1 (kokuren-clone). Thread: https://geistrank.slophilia.com/t/27
Design: `evaluation/comparison-experiment-design.md` §3 (arm C) and §5
(metrics: revisions to pass, new violations introduced by revision).
Runner: `evaluation/run_revision_round.py` (extract with extractor v1
prose mode → Python linter → Lean driver; Lean authoritative on
disagreement). Pinned versions: same as the comparison experiment
(extractor v1, `ir_to_text.py` v1 renderings, Lean 4.36.0).
Follows measurement #1 (`RUN.md`); this round closes its recorded
limitation (reviser knew case identity + ground truth).

## Protocol (blind, as run)

- The reviser was a fresh subagent briefed with ONLY the rendered free
  text (with the `Source: <case-id>.json` header line removed) plus the
  checker violation list — no case identity, no benchmark ground truth,
  no other repo files, no checker/Lean runs by the reviser itself.
- Revision input (legitimate loop input): rendered text + violation list.
  One minimal line edit per draft; same sentence patterns as the
  rendering, so the extractor's expected forms are preserved.
- After the round: extract, lint, Lean-verify (lane runs the runner).
  Stop at `pass`, or after 3 rounds (not reached here).
- "New violations" = requirements failing after the round that did not
  fail before it (read off the Lean verdict + linter verdict).

## Result — both cases pass in 1 round, 0 new violations

| Case | Pre-revision (arm C v1, recorded) | Round 1 revision (blind) | Post-round 1 |
|---|---|---|---|
| r02-no-question | fail:R02 (a recommendation references no frozen clinical question) | R-HPV-01: `This recommendation addresses no clinical question.` → `This recommendation addresses CQ1.` | **pass** — linter exit 0 `VERDICT: pass`, Lean exit 0 `Verdict.pass`, UNKNOWN 0; extracted R-HPV-01 questionIds `[CQ1]` |
| r08-unknown-evidence | fail:R08 (a cited evidence ID is not in the registry) | R-HPV-01: `The evidence is E99.` → `The evidence is E01.` | **pass** — linter exit 0 `VERDICT: pass`, Lean exit 0 `Verdict.pass`, UNKNOWN 0; extracted R-HPV-01 evidenceIds `[E01]` |

- **Revisions to pass: 1 / 1** (both cases; cumulative across #1+#2: 4/4 in 1 round).
- **New violations introduced by revision: 0 / 0** (post-round verdict is
  a clean pass, so no requirement newly fails).
- Linter and Lean agree on both revised cases (no disagreement to report).
- Extraction fidelity: the extractor captured both revisions exactly
  (added CQ1 reference; replaced evidence ID) — no extraction loss.

## Blindness — what it is and is not

- The reviser's brief contained no case identity and no ground truth; it
  chose CQ1 for R-HPV-01 (the general "offer self-sampling" recommendation)
  and E01 (already cited elsewhere in the same draft) from the text alone.
- Caveat, recorded not hidden: the reviser is a subagent of this lane and
  shares the parent run's context in principle; blindness here means
  "identity withheld from the brief and not used", not an air-gapped
  independent model. A fully independent-model blind round (different
  model family, no shared context) is still open — see design §5 open
  items (independent-model judge).
- The `Source:` header line was stripped from the blind copies, so the
  revised files differ from `evaluation/rendered/*.md` by that line plus
  the one fix line. The runner does not read the header (extraction is
  unaffected; both extracted JSONs are complete 5-recommendation IRs).

## Note on the r08 fix and the vacuous-content question

The r08 revision is a genuine fix (replaces an unregistered ID with a
registered one), not a vacuous-content case. Open item (g)
(`limit-meaningless-exception`): whether vacuous content counts as
present is still a spec question for the thread; the revision metric
alone cannot tell a genuine fix from a Goodhart fix. Same standing note
as measurement #1.

## Reproducibility

- `python3 evaluation/run_revision_round.py r02-no-question evaluation/results/revision-rounds/r02-no-question.rev1.md 1` — exit 0.
- `python3 evaluation/run_revision_round.py r08-unknown-evidence evaluation/results/revision-rounds/r08-unknown-evidence.rev1.md 1` — exit 0.
- Revised texts: `evaluation/results/revision-rounds/r02-no-question.rev1.md`,
  `evaluation/results/revision-rounds/r08-unknown-evidence.rev1.md`.
- Extracted IR: `evaluation/results/revision-rounds/*.rev1.extracted.json`.
- Pre-revision verdicts: arm C v1 run, S1 17/17 matched (see
  `evaluation/comparison-experiment-results.md`, Arm C v1 section);
  linter on the arm C v1 extracted JSONs re-confirmed this run
  (`fail [R02 ...]`, `fail [R08 ...]`, UNKNOWN 0 / 1).
