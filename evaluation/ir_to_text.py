#!/usr/bin/env python3
"""Deterministic IR -> free-text rendering — Quest 005, Day 13–14 (005-I).

Renders a guideline IR JSON document (the same format `evaluation/linter.py`
and the Lean importer read) into free-text prose, for arm C of the
Day 13–14 comparison experiment (`evaluation/comparison-experiment-design.md`
§3). The rendering is part of the arm, not of the case: the same template
renders every S1 benchmark case and the S2 free-text set, so the
extraction loss measured on arm C is a property of the extractor, not of
ad-hoc wording choices per case.

Properties:
- Deterministic: same input bytes -> same output bytes. No timestamps,
  no randomness, no model calls. The header records the source file
  and this script's version, not a generation time.
- Lossless in prose: every IR field that carries meaning is rendered in
  words — id, questions, population, appliesWhen, contraindications,
  intervention, comparator, direction, strength, certainty, evidence
  ids, exception reason, review record, priorityOver, topic. Nothing is
  dropped; a field the renderer cannot phrase is rendered verbatim
  (e.g. an unrecognised certainty string is written as-is, so the
  extractor / importer can still record it as unknown).
- Free text, not controlled format: section headings are prose
  ("Recommendation R-HPV-01 — ..."), fields are sentences, not
  "- Field: value" lines. Extractor v0 only parses the controlled
  format, so this rendering is expected to extract ~0 fields — that
  extraction loss IS the arm C measurement (design §5: C < D, the gap
  being extraction loss, not `verify`).

Usage:
  python3 evaluation/ir_to_text.py <case.json> [--output out.md]
  python3 evaluation/ir_to_text.py --all-cases [--outdir evaluation/rendered]

What this does NOT claim: the rendered text is not a new draft and not
a clinical guideline (SPEC.md §2 wording rule). It is a rendering of
an IR document for the comparison experiment only.
"""
import argparse
import hashlib
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
VERSION = "v1"

# Prose phrases for the 8 frozen condition variables (scope.md).
VAR_PROSE = {
    "age30_60": "women aged 30-60",
    "pregnant": "pregnant",
    "livingWithHIV": "living with HIV",
    "overdue": "overdue for screening",
    "selfSampleOffered": "offered a self-sample",
    "pcrAssay": "a PCR-based assay is used",
    "signalAssay": "a signal-amplification assay is used",
    "positiveSelfSample": "a positive HPV self-sample",
}


def cond_prose(e):
    """A condition expression as an English phrase (deterministic)."""
    if not isinstance(e, dict):
        return json.dumps(e)
    if "var" in e:
        return VAR_PROSE.get(e["var"], e["var"])
    if "tru" in e:
        return "in all cases"
    if "fls" in e:
        return "in no case"
    if "not" in e:
        inner = cond_prose(e["not"])
        return f"not ({inner})"
    if "and" in e:
        ops = e["and"]
        return " and ".join(f"({cond_prose(o)})" for o in ops)
    if "or" in e:
        ops = e["or"]
        return " or ".join(f"({cond_prose(o)})" for o in ops)
    if "unknown" in e:
        return f"an unparseable condition ({e['unknown']})"
    return json.dumps(e)


def is_trivial(e):
    return isinstance(e, dict) and e.get("tru") is True


def is_empty(e):
    return isinstance(e, dict) and e.get("fls") is True


def join_ids(ids):
    if not ids:
        return "no evidence cited"
    if len(ids) == 1:
        return ids[0]
    return ", ".join(ids[:-1]) + " and " + ids[-1]


def render_recommendation(r):
    rid = r.get("id", "?")
    lines = [f"## Recommendation {rid} — {r.get('intervention', '')}",
             ""]
    qids = r.get("questionIds") or []
    if qids:
        lines.append(f"This recommendation addresses {join_ids(qids)}.")
    else:
        lines.append("This recommendation addresses no clinical question.")
    pop = cond_prose(r.get("population", {"tru": True}))
    lines.append(f"It applies to {pop}.")
    aw = r.get("appliesWhen")
    if aw is not None and not is_trivial(aw):
        lines.append(f"It applies when {cond_prose(aw)}.")
    contra = r.get("contraindications")
    if contra is not None and not is_empty(contra):
        lines.append(f"It does not apply when {cond_prose(contra)}.")
    comp = r.get("comparator")
    if comp:
        lines.append(f"The intervention is {r.get('intervention', '')}, "
                     f"compared with {comp}.")
    else:
        lines.append(f"The intervention is {r.get('intervention', '')}, "
                     "with no specified comparator.")
    direction = r.get("direction", "?")
    if direction == "for":
        dir_phrase = "for the intervention"
    elif direction == "against":
        dir_phrase = "against the intervention"
    else:
        dir_phrase = f"in an unrecognised direction ({direction})"
    strength = r.get("strength", "?")
    certainty = r.get("certainty", "?")
    lines.append(f"The direction is {dir_phrase}, the strength is "
                 f"{strength}, and the certainty is {certainty}.")
    lines.append(f"The evidence is {join_ids(r.get('evidenceIds') or [])}.")
    topic = r.get("topic")
    if topic:
        lines.append(f"The topic is {topic}.")
    prio = r.get("priorityOver") or []
    if prio:
        lines.append(f"This recommendation takes priority over "
                     f"{join_ids(prio)}.")
    exc = r.get("exceptionReason")
    if exc:
        lines.append(f"Exception reason: {exc}")
    rev = r.get("reviewRecord")
    if rev:
        lines.append(f"Review record: {rev}")
    lines.append("")
    return "\n".join(lines)


def render(doc, source_name, source_sha):
    lines = [
        "# Guideline draft — deterministic IR rendering (research use only)",
        "",
        "Rendered deterministically from IR JSON by "
        f"evaluation/ir_to_text.py {VERSION} (arm C, Day 13-14 comparison "
        "experiment). This is a rendering of a formal-model document for "
        "the extraction-loss measurement; it asserts no medical "
        "correctness and is not a clinical guideline (SPEC.md §2).",
        f"Source: {source_name} (SHA-256 {source_sha}).",
        "",
        "## Overview",
        "",
        "This mini-guideline covers HPV self-sampling as a "
        "specimen-collection method in cervical cancer screening.",
        "",
    ]
    for r in doc.get("recommendations", []):
        lines.append(render_recommendation(r))
    unknowns = doc.get("unknown") or []
    if unknowns:
        lines.append("## Unresolved fields recorded by the extractor")
        lines.append("")
        for u in unknowns:
            lines.append(f"- {u.get('recommendation')}: "
                         f"{u.get('field')} — {u.get('reason')}")
        lines.append("")
    return "\n".join(lines)


def render_file(path):
    text = pathlib.Path(path).read_text()
    doc = json.loads(text)
    sha = hashlib.sha256(text.encode()).hexdigest()
    return render(doc, pathlib.Path(path).name, sha)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("case", nargs="?",
                    help="guideline IR JSON file to render")
    ap.add_argument("--output", help="write output here (default: stdout)")
    ap.add_argument("--all-cases", action="store_true",
                    help="render every case in benchmarks/benchmark.jsonl")
    ap.add_argument("--outdir", default="evaluation/rendered",
                    help="output directory for --all-cases")
    args = ap.parse_args(argv)
    if args.all_cases:
        jsonl = ROOT / "benchmarks" / "benchmark.jsonl"
        cases = [json.loads(l) for l in jsonl.read_text().splitlines()
                 if l.strip()]
        outdir = ROOT / args.outdir
        outdir.mkdir(parents=True, exist_ok=True)
        for c in cases:
            src = ROOT / "benchmarks" / c["file"]
            out = render_file(src)
            dest = outdir / (pathlib.Path(c["file"]).stem + ".md")
            dest.write_text(out)
            print(f"{c['id']}: {dest.relative_to(ROOT)}")
        return 0
    if not args.case:
        ap.error("a case JSON file is required (or --all-cases)")
    out = render_file(args.case)
    if args.output:
        pathlib.Path(args.output).write_text(out)
    else:
        sys.stdout.write(out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
