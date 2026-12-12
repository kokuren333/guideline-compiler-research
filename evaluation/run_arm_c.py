#!/usr/bin/env python3
"""Run arm C with extractor v1 (prose mode) on S1 — Quest 005, Day 13-14.

Reads benchmarks/benchmark.jsonl, renders each case with
evaluation/ir_to_text.py v1 (already in evaluation/rendered/), extracts it
with extractor/cpg_extract.py --prose, writes the extracted IR to
evaluation/results/arm-c-v1/<id>.extracted.json, runs each extracted IR
through the Lean driver (evaluation/benchmark-run.lean) and compares the
actual verdict with the expected one, and scores field-level agreement of
the extracted IR against the source case JSON.

Exit 0 iff every extracted case's verdict matches its expected verdict
(import-error cases included: their extracted IR must still import-error).
Field F1 is reported, not gated: the two import-error cases lose one field
each by design (unknown direction / unregistered condition variable), and
r08 loses nothing (E99 is kept and recorded).

Run from the repo root:  python3 evaluation/run_arm_c.py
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
import ir_to_text  # noqa: E402
import cpg_extract  # noqa: E402

JSONL = ROOT / "benchmarks" / "benchmark.jsonl"
OUTDIR = ROOT / "evaluation" / "results" / "arm-c-v1"
REGISTRY = ROOT / "examples" / "mvp-hpv" / "evidence-registry.json"
QUESTIONS = ["CQ1", "CQ2", "CQ3"]

FIELDS = ["id", "questionIds", "population", "intervention", "comparator",
          "direction", "strength", "certainty", "evidenceIds",
          "exceptionReason", "reviewRecord", "contraindications",
          "priorityOver", "topic"]


def field_counts(src_recs, got_recs):
    """(matched, source-fields, extracted-fields) over index-aligned recs."""
    matched = total_src = total_got = 0
    for i in range(max(len(src_recs), len(got_recs))):
        s = src_recs[i] if i < len(src_recs) else None
        g = got_recs[i] if i < len(got_recs) else None
        keys = set(FIELDS)
        for rec in (s, g):
            if rec and "appliesWhen" in rec:
                keys.add("appliesWhen")
        for k in keys:
            sv = s.get(k, "<absent>") if s else "<absent>"
            gv = g.get(k, "<absent>") if g else "<absent>"
            if s:
                total_src += 1
            if g:
                total_got += 1
            if s and g and sv == gv:
                matched += 1
    return matched, total_src, total_got


def main():
    cases = [json.loads(l) for l in JSONL.read_text().splitlines()
             if l.strip()]
    registry = cpg_extract.load_registry(str(REGISTRY))
    OUTDIR.mkdir(parents=True, exist_ok=True)
    rows = []
    failures = 0
    tot_m = tot_s = tot_g = 0
    for c in cases:
        src_path = ROOT / "benchmarks" / c["file"]
        src = json.loads(src_path.read_text())
        text = ir_to_text.render_file(str(src_path))
        got = cpg_extract.parse_prose_draft(text, registry=registry,
                                            questions=QUESTIONS)
        out_path = OUTDIR / (src_path.stem + ".extracted.json")
        out_path.write_text(json.dumps(got, indent=2, ensure_ascii=False)
                            + "\n")
        m, ts, tg = field_counts(src["recommendations"],
                                 got["recommendations"])
        tot_m += m
        tot_s += ts
        tot_g += tg
        rc, verdict, unknown, out, err = run_case(out_path)
        actual = normalise(verdict)
        ok = actual == c["expected_verdict"]
        if not ok:
            failures += 1
        rows.append((c["id"], c["category"], c["expected_verdict"], actual,
                     "OK" if ok else "MISMATCH", m, ts, len(got["unknown"])))
    print(f"{'case':<32} {'category':<14} {'expected':<16} "
          f"{'actual':<16} {'result':<9} {'fields':>7} {'unk':>3}")
    for cid, cat, exp, act, res, m, ts, unk in rows:
        print(f"{cid:<32} {cat:<14} {exp:<16} {act:<16} {res:<9} "
              f"{m}/{ts:>4} {unk:>3}")
    precision = tot_m / tot_g if tot_g else 0.0
    recall = tot_m / tot_s if tot_s else 0.0
    f1 = (2 * precision * recall / (precision + recall)
          if precision + recall else 0.0)
    n_det = sum(1 for r in rows if r[1] == "detected"
                and r[3] == r[2] and r[2].startswith(("fail", "pending")))
    print(f"\n{len(rows)} cases, {len(rows) - failures} matched, "
          f"{failures} mismatched; detected violations: {n_det}/8")
    print(f"Field-level: matched {tot_m}/{tot_s} source fields "
          f"(precision {precision:.3f}, recall {recall:.3f}, F1 {f1:.3f})")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
