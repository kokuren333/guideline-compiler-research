# lean

GuidelineIR.lean, Conflict.lean, GradePolicy.lean, Soundness.lean live here. See SPEC.md §5.

## Status (Day 3–4, 2026-12-13, kokuren-clone lane 1)

- `GuidelineCompiler/GuidelineIR.lean` — the Guideline IR: 8 frozen condition
  variables, condition expressions + evaluation, `Recommendation`, `Applies`
  semantics, `Conflict` / `ConflictAt` definitions, decidable Bool checks for
  R01 / R02 / R07 / R08, and the 256-state enumeration `allStates`.
  The coverage lemma for `allStates` is Day 5–7 work (theorem A), not claimed here.
- `GuidelineCompiler/MvpHpv.lean` — the 5 frozen MVP skeletons R-HPV-01…05
  as Lean data, plus `#eval` smoke checks (all `true`, 256 states).
- `GuidelineCompiler.lean` — library root (imports both modules).

## Verify

Toolchain: Lean 4.36.0 via elan (`lean-toolchain` pins it).

```sh
cd lean
lake build   # exit 0; #print axioms audit in the build log
```

Audit rule (absolute): no `sorry` / `admit` / unapproved axioms.
`#print axioms` must show only propext / Classical.choice / Quot.sound.
Current status: `applies_eq_true` depends on `[propext]` only; all other
audited theorems depend on no axioms.
