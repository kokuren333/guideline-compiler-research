#!/usr/bin/env python3
"""Run the 005-G ANTITHESIS benchmark (Day 11-12, Quest 005).

Reads benchmarks/benchmark.jsonl, runs each case through the Lean driver
(evaluation/benchmark-run.lean, from lean/ after `lake build`), and checks
the actual verdict against the expected one. A case passes the runner iff
actual == expected_verdict. For `limit` cases the expected verdict is
`pass` — the defect is real but outside the checker's guarantee scope, and
the case is recorded as undetected (detected=false) rather than hidden.

Exit code 0 iff every case matches its expected verdict.
Run from the repo root:  python3 benchmarks/run_benchmark.py
"""
import json
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
JSONL = ROOT / "benchmarks" / "benchmark.jsonl"
LEAN_DIR = ROOT / "lean"
DRIVER = ROOT / "evaluation" / "benchmark-run.lean"


def run_case(path):
    p = subprocess.run(
        ["lake", "env", "lean", "--run", str(DRIVER), str(path)],
        cwd=LEAN_DIR, capture_output=True, text=True, timeout=300)
    verdict = None
    unknown = None
    # The Verdict repr can span lines (fail/pending carry a list), so match
    # across the whole output instead of line by line.
    m = re.search(r"VERDICT: (.*?)\nUNKNOWN:", p.stdout, re.DOTALL)
    if m:
        verdict = re.sub(r"\s+", " ", m.group(1)).strip()
    elif "IMPORT-ERROR:" in p.stdout:
        verdict = "import-error"
    m2 = re.search(r"UNKNOWN: (\d+)", p.stdout)
    if m2:
        unknown = m2.group(1)
    return p.returncode, verdict, unknown, p.stdout, p.stderr


def normalise(verdict):
    """Map a Lean Verdict repr to the benchmark.jsonl expected form.
    The repr is namespace-qualified (GuidelineCompiler.Verdict.pass)."""
    if verdict is None:
        return "?"
    if verdict.endswith(".pass"):
        return "pass"
    if ".fail" in verdict:
        # Verdict.fail ["R01: ..."] -> fail:R01
        for req in ("R01", "R02", "R04", "R07", "R08", "R09", "R10"):
            if f'"{req}:' in verdict:
                return f"fail:{req}"
        return "fail:?"
    if ".pending" in verdict:
        return "pending:R07"
    if verdict == "import-error":
        return "import-error"
    return "?"


def main():
    cases = [json.loads(l) for l in JSONL.read_text().splitlines() if l.strip()]
    rows = []
    failures = 0
    for c in cases:
        path = ROOT / "benchmarks" / c["file"]
        rc, verdict, unknown, out, err = run_case(path)
        actual = normalise(verdict)
        ok = actual == c["expected_verdict"]
        if not ok:
            failures += 1
        rows.append((c["id"], c["category"], c["expected_verdict"], actual,
                     "OK" if ok else "MISMATCH", c["detected"]))
    print(f"{'case':<32} {'category':<14} {'expected':<16} "
          f"{'actual':<16} {'result':<9} detected")
    for cid, cat, exp, act, res, det in rows:
        print(f"{cid:<32} {cat:<14} {exp:<16} {act:<16} {res:<9} {det}")
    n_det = sum(1 for r in rows if r[5] and r[1] == "detected")
    n_lim = sum(1 for r in rows if r[1] == "limit")
    n_imp = sum(1 for r in rows if r[1] == "import-error")
    print(f"\n{len(rows)} cases, {len(rows) - failures} matched, "
          f"{failures} mismatched; detected violations: {n_det}, "
          f"recorded limits (undetected): {n_lim}, import errors: {n_imp}")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
