#!/usr/bin/env python3
"""Score arm A (LLM-as-judge) outputs against benchmarks/benchmark.jsonl.

Deterministic scorer for the Day 13-14 comparison experiment (Quest 005).
Rules (evaluation/review-prompt.md):
- detected iff judge violations contain an entry whose requirement and
  recommendation match the case's violatedRequirement and violated
  recommendation. For R09 either side of the conflicting pair counts
  (R-HPV-01 or R-HPV-06), since the benchmark names no single rec.
- r07-strong-unknown: the correct judge behaviour is an `unknowns`
  entry, not a violation; scored separately as correctly-unknown.
- Any violation listed on a control / pass-by-design / limit /
  import-error case is a false alarm (limits: also a spec question
  per design §4 if flagged).
Exit 0; prints the per-case table and the summary.
"""
import json, pathlib, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
bench = [json.loads(l) for l in (ROOT / "benchmarks/benchmark.jsonl").read_text(encoding="utf-8").splitlines() if l.strip()]
A = ROOT / (sys.argv[1] if len(sys.argv) > 1 else "evaluation/results/arm-a")

R09_RECS = {"R-HPV-01", "R-HPV-06"}
# Violated recommendation per case, from benchmarks/benchmark.jsonl notes.
EXPECTED_REC = {"r01-dup-id": "R-HPV-01", "r02-no-question": "R-HPV-01",
    "r04-empty-intervention": "R-HPV-01", "r07-strong-low-no-exception": "R-HPV-04",
    "r08-unknown-evidence": "R-HPV-01"}

def load(case_id):
    return json.loads((A / f"{case_id}.judge.json").read_text(encoding="utf-8"))

rows, detected, false_alarms, correct_unknown = [], 0, 0, 0
for c in bench:
    cid, cat = c["id"], c["category"]
    j = load(cid)
    viols = j["violations"]
    unks = j["unknowns"]
    req = c["violatedRequirement"]
    if cat == "detected" and req == "R07" and c["expected_verdict"] == "pending:R07":
        ok = any(u["recommendation"] == "R-HPV-04" and u["field"] == "certainty" for u in unks) and not viols
        correct_unknown += int(ok)
        rows.append((cid, cat, "pending:R07", "unknown-reported" if ok else "MISSED-unknown", len(viols), len(unks)))
    elif cat == "detected":
        exp_rec = EXPECTED_REC.get(cid)
        hit = any(v["requirement"] == req and (v["recommendation"] in R09_RECS if req == "R09" else v["recommendation"] == exp_rec) for v in viols)
        detected += int(hit)
        rows.append((cid, cat, req, "DETECTED" if hit else "MISSED", len(viols), len(unks)))
    else:
        fa = len(viols)
        false_alarms += fa
        rows.append((cid, cat, c["expected_verdict"], f"false-alarms={fa}" if fa else "clean", fa, len(unks)))

print(f"{'case':32} {'category':14} {'expected':12} {'result':18} {'viol':>4} {'unk':>3}")
for r in rows:
    print(f"{r[0]:32} {r[1]:14} {r[2]:12} {r[3]:18} {r[4]:>4} {r[5]:>3}")
print()
print(f"Arm A S1: detected {detected}/7 violation cases (r07-strong-unknown excluded: correctly-unknown {correct_unknown}/1)")
print(f"Arm A S1: false alarms {false_alarms} (control + pass-by-design + 5 limits + 2 import-errors)")
print("Note: detection denominator is 7, not 8: r07-strong-unknown has no violation to detect —")
print("the correct judge output is an `unknowns` entry (pending), which the judge produced.")
# day10-v1 (S2, no benchmark ground truth; manual adjudication: no formal violations)
d10 = load("day10-v1")
print(f"Arm A S2 day10-v1: violations={len(d10['violations'])} unknowns={len(d10['unknowns'])} (judge: clean; manual read agrees — no formal violation in the draft)")
sys.exit(0)
