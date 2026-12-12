/-
Round-trip check: extractor output -> Lean `Guideline` — Quest 005, Day 8–9 (005-E).
Thread: https://geistrank.slophilia.com/t/27

Usage (from the repo root, after `lake build`):

  python3 extractor/cpg_extract.py examples/mvp-hpv/draft-controlled.md \
    --registry examples/mvp-hpv/evidence-registry.json \
    --questions CQ1,CQ2,CQ3 > /tmp/mvp-extracted.json
  lake env lean --run evaluation/json-roundtrip.lean /tmp/mvp-extracted.json

The check imports the extractor JSON with `GuidelineCompiler.JsonImport`,
then compares the result against the frozen hand-written `mvpGuideline`
(`MvpHpv.lean`, Day 3–4) with decidable equality, and runs `verify` on
both. Exit code 0 iff the imported guideline is byte-for-byte the frozen
one (same recommendations, same registry, same answer statuses).

What this does NOT claim: the verdict of `verify` on the frozen MVP draft
is whatever it is (currently `pass` on all of R01 / R02 / R04 / R07 / R08 /
R09 / R10, after the R09 modelling decision of t/27 seq 12 was applied to
the frozen data). The round-trip only proves the importer is faithful: the
verdict on imported data equals the verdict on the frozen data, because
the data are equal. The R09 modelling decision itself is SPEC.md §10 Q4,
decided and implemented 2026-12-13.
-/

import GuidelineCompiler.JsonImport
import GuidelineCompiler.MvpHpv
import GuidelineCompiler.Verifier

open GuidelineCompiler

def main (args : List String) : IO UInt32 := do
  match args with
  | [path] => do
    let text ← IO.FS.readFile path
    match Lean.Json.parse text with
    | .error e => do
      IO.eprintln s!"JSON parse error: {e}"
      return 1
    | .ok j =>
      match parseGuideline mvpEvidenceRegistry mvpQuestionStatuses j with
      | .error e => do
        IO.eprintln s!"import error: {e}"
        return 1
      | .ok res => do
        let eq := res.guideline == mvpGuideline
        IO.println s!"imported recommendations: {res.guideline.recommendations.length}"
        IO.println s!"unknown fields: {res.unknown.length}"
        for u in res.unknown do
          IO.println s!"  unknown: {u.recId} / {u.field} : {u.reason}"
        IO.println s!"equals frozen mvpGuideline: {eq}"
        IO.println s!"verify mvpQuestions (imported): {repr (verify mvpQuestions res.guideline)}"
        IO.println s!"verify mvpQuestions (frozen):   {repr (verify mvpQuestions mvpGuideline)}"
        return if eq then 0 else 1
  | _ => do
    IO.eprintln "usage: json-roundtrip.lean <extractor-output.json>"
    return 2
