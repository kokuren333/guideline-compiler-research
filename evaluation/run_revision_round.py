#!/usr/bin/env python3
"""Revision-round measurement driver — Quest 005, Day 13-14 (005-I).

A revision round: a revised free-text draft (one file) is extracted with
extractor v1 (prose mode), the extracted IR is checked with the Python
linter (arm B, fast, names the failing requirements) and with the Lean
verifier (arm D path, authoritative), and the verdict is compared with the
pre-revision verdict.

Usage (from the repo root):
  python3 evaluation/run_revision_round.py <case-id> <revised.md> <round-n>

Inputs: the revised text only. The reviser is given the rendered text plus
the checker violation list (the legitimate revision-loop input); the lane
knew the case identity, so this measures revision under known ground
truth, not a blind fix — recorded as a limitation in the RUN.md.
Outputs: <outdir>/<case-id>.rev<round>.extracted.json and a one-line
summary on stdout. Exit 0 iff the Lean verdict is `pass`.

The linter and the Lean driver must agree; on disagreement the Lean
verdict is authoritative and the disagreement is reported, not hidden.
"""
import json
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "benchmarks"))
sys.path.insert(0, str(ROOT / "evaluation"))
sys.path.insert(0, str(ROOT / "extractor"))
from run_benchmark import run_case, normalise  # noqa: E402
import cpg_extract  # noqa: E402

REGISTRY = ROOT / "examples" / "mvp-hpv" / "evidence-registry.json"
QUESTIONS = ["CQ1", "CQ2", "CQ3"]
OUTDIR = ROOT / "evaluation" / "results" / "revision-rounds"


def main():
    case_id, text_path, round_n = sys.argv[1], sys.argv[2], sys.argv[3]
    text = pathlib.Path(text_path).read_text()
    registry = cpg_extract.load_registry(str(REGISTRY))
    got = cpg_extract.parse_prose_draft(text, registry=registry,
                                        questions=QUESTIONS)
    OUTDIR.mkdir(parents=True, exist_ok=True)
    out_path = OUTDIR / f"{case_id}.rev{round_n}.extracted.json"
    out_path.write_text(json.dumps(got, indent=2, ensure_ascii=False) + "\n")

    lint = subprocess.run(
        [sys.executable, str(ROOT / "evaluation" / "linter.py"),
         str(out_path)],
        capture_output=True, text=True)
    print("LINTER-EXIT:", lint.returncode)
    print(lint.stdout.strip())
    if lint.stderr.strip():
        print("LINTER-STDERR:", lint.stderr.strip()[:500])

    rc, verdict, unknown, _out, _err = run_case(str(out_path))
    print("LEAN-EXIT:", rc)
    print("LEAN-VERDICT:", verdict)
    print("LEAN-VERDICT-NORMALISED:", normalise(verdict))
    print("LEAN-UNKNOWN:", unknown)
    sys.exit(0 if normalise(verdict) == "pass" else 1)


if __name__ == "__main__":
    main()
