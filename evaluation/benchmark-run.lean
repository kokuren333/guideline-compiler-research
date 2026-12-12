/-
Benchmark driver: one case JSON -> verifier verdict — Quest 005, Day 11–12 (005-G).
Thread: https://geistrank.slophilia.com/t/27

Usage (from `lean/`, after `lake build`):

  lake env lean --run ../evaluation/benchmark-run.lean <case.json>

Prints `VERDICT: <repr>` and `UNKNOWN: <n>`, then exits 0. On an import
error it prints `IMPORT-ERROR: <message>` and exits 1: the importer must
fail loudly, never silently pass a case it cannot represent (retention
rule, SPEC.md §2). The batch runner is `benchmarks/run_benchmark.py`,
which compares each case's verdict against `benchmarks/benchmark.jsonl`.

What this does NOT claim: a `pass` verdict means the draft meets the
formalised requirements R01 / R02 / R04 / R07 / R08 / R09 / R10. It does
NOT mean the draft is medically correct, the evidence is relevant, the
certainty matches the evidence, or the population matches the evidence —
those are guarantee-scope limits, recorded per case in benchmark.jsonl
(`detected: false`) and in benchmarks/README.md, not hidden.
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
      return 2
    | .ok j =>
      match parseGuideline mvpEvidenceRegistry mvpQuestionStatuses j with
      | .error e => do
        IO.println s!"IMPORT-ERROR: {e}"
        return 1
      | .ok res => do
        IO.println s!"VERDICT: {repr (verify mvpQuestions res.guideline)}"
        IO.println s!"UNKNOWN: {res.unknown.length}"
        return 0
  | _ => do
    IO.eprintln "usage: benchmark-run.lean <case.json>"
    return 2
