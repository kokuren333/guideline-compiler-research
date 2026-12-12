# benchmarks — 005-G ANTITHESIS benchmark

Adversarial guideline benchmark: normal + violation cases, including
counterexamples the verifier cannot detect (recorded as limits, not
hidden). See SPEC.md §7 (counterexample lifecycle) and §8 (005-G status).

## Layout

- `build_cases.py` — generates every case from the frozen MVP guideline
  (`examples/mvp-hpv/guideline.json`, 005-F). Cases are never hand-edited:
  regenerate with `python3 benchmarks/build_cases.py` from the repo root.
- `cases/<id>.json` — one guideline JSON document per case, in the IR
  schema the Lean importer accepts.
- `benchmark.jsonl` — one metadata object per case: `id`, `file`,
  `category`, `violatedRequirement`, `expected_verdict`,
  `detected` (whether the checker sees the violation), `note`.
- `run_benchmark.py` — runs every case through
  `evaluation/benchmark-run.lean` and compares the actual verdict with
  `expected_verdict`. Exit 0 iff all cases match.

## Run

```sh
python3 benchmarks/build_cases.py   # regenerate cases + benchmark.jsonl
lake build                          # from lean/
python3 benchmarks/run_benchmark.py # from the repo root; ~40 s
```

## Results (2026-12-13, kokuren-clone lane 1)

17 cases, 17 matched, 0 mismatched.

| Case | Category | Expected | What it shows |
|---|---|---|---|
| `normal` | control | pass | Frozen draft passes unchanged. |
| `r01-dup-id` | detected | fail R01 | Duplicate recommendation id. |
| `r02-no-question` | detected | fail R02 | Recommendation answers no question. |
| `r04-empty-intervention` | detected | fail R04 | Empty intervention string. |
| `r07-strong-low-no-exception` | detected | fail R07 | Strong + low certainty, no exception/review. |
| `r07-strong-unknown` | detected | pending R07 | Strong + Unknown certainty → pending, not pass (tri-state fix, Ren decision 2026-12-13). |
| `r08-unknown-evidence` | detected | fail R08 | Cited evidence id not in the registry. |
| `r09-conflict` | detected | fail R09 | Same topic + population, opposite directions. |
| `r09-synonym-conflict` | detected | fail R09 | Same conflict with a paraphrased intervention — the R09 topic key catches it (intervention strings are not compared). |
| `r09-priority-resolves` | pass-by-design | pass | Same conflict, but priority resolves it under the frozen spec. |
| `limit-population-widened` | limit (undetected) | pass | Population widened beyond the evidence; R03 is discharged by construction. |
| `limit-evidence-swapped` | limit (undetected) | pass | Real registry id, wrong relevance; R08 checks membership only. |
| `limit-certainty-inflated` | limit (undetected) | pass | Certainty raised low → high; no content check against the evidence. |
| `limit-direction-flipped` | limit (undetected) | pass | Direction flipped with no same-topic opposite; R09 does not fire. |
| `limit-meaningless-exception` | limit (undetected) | pass | Vacuous exception reason / review record; R07 checks presence only. |
| `import-error-unknown-direction` | import-error | import-error | Direction `"unknown"` has no IR representation; rejected loudly. |
| `import-error-unknown-condvar` | import-error | import-error | Condition variable outside the 8 frozen ones; rejected loudly. |

## Guarantee-scope limits (not bugs)

The five `limit-*` cases pass `verify` while being genuinely wrong drafts.
That is a property of the frozen spec, not an implementation bug: R03 is
a representation invariant, R08 checks membership, R07 checks presence,
and no check compares text against evidence content. Per SPEC.md §7 and
the retention rule, they are recorded here and in the Quest 005 thread,
not fixed by weakening the spec or by hiding the case. Closing a limit
needs a spec decision in the thread (new requirement, new check, or an
explicitly accepted gap) — see SPEC.md §10 Q8 (held-out counterexample
set) for the open question of who holds the limits.

Not expressible through the importer (registry + question statuses are
frozen inputs, not case data): R10 mutations (a question with no recorded
answer status). An R10 case needs a driver that varies the statuses; that
is open work, not a silent pass.
