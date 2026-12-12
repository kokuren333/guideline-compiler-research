#!/usr/bin/env python3
"""Arm B linter — Quest 005, Day 13–14 (005-I).

A plain-Python implementation of the same R-checks the Lean verifier
(`lean/GuidelineCompiler/Verifier.lean`) runs, over the same IR JSON.
No Lean, no proofs: the B-vs-D comparison in
`evaluation/comparison-experiment-design.md` is "same spec, proved vs
unproved checker", so this file must track the Lean semantics exactly.
Where the two disagree, the Lean verifier is authoritative and the
disagreement is a spec question to report in t/27, not a silent fix.

Checks (frozen, SPEC.md §5.2): R01 unique ids, R02 references a frozen
clinical question, R04 non-empty intervention / comparator, R07 GRADE
exception policy (tri-state: Strong + Unknown certainty is `pending`,
never a pass — the defect duet found in `gradeExceptionOk`, Ren decision
2026-12-13 seq 6), R08 cited evidence in the registry, R09 no conflict
(exhaustive over the 256 states of the 8 frozen condition variables),
R10 every frozen question has a recorded answer status.

Verdict combine: `fail` dominates, then `pending`, then `pass`.
An import error (unparseable condition expression, unknown direction /
strength / condition variable) exits 1 and prints `IMPORT-ERROR:` —
the linter must fail loudly, never silently pass a case it cannot
represent (retention rule, SPEC.md §2). An unrecognised certainty
string is NOT an import error: it becomes `Certainty.Unknown` and is
recorded in the `unknown` list, exactly as `JsonImport.parseCertainty`
does.

Usage:
  python3 evaluation/linter.py <case.json> [--registry ...] [--questions ...]
  python3 evaluation/linter.py --benchmark [--root .]

Output mirrors `evaluation/benchmark-run.lean`: `VERDICT: ...` and
`UNKNOWN: <n>`. The `--benchmark` mode prints the same table as
`benchmarks/run_benchmark.py` and exits non-zero on any mismatch.

What a `pass` does NOT claim: same scope as the Lean verdict — the
draft meets the formalised requirements R01 / R02 / R04 / R07 / R08 /
R09 / R10. It does NOT mean the draft is medically correct, the
evidence is relevant, or the certainty matches the evidence (SPEC §2).
"""
import argparse
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent

# Frozen condition variables, in bit order (GuidelineIR.CondVar.toNat):
# age30_60=0, pregnant=1, livingWithHIV=2, overdue=3,
# selfSampleOffered=4, pcrAssay=5, signalAssay=6, positiveSelfSample=7.
COND_VARS = ["age30_60", "pregnant", "livingWithHIV", "overdue",
             "selfSampleOffered", "pcrAssay", "signalAssay",
             "positiveSelfSample"]
VAR_BIT = {v: i for i, v in enumerate(COND_VARS)}

DEFAULT_REGISTRY = ROOT / "examples" / "mvp-hpv" / "evidence-registry.json"
DEFAULT_QUESTIONS = ROOT / "examples" / "mvp-hpv" / "clinical-questions.md"


class ImportError_(Exception):
    pass


# --- Condition expressions (JsonImport.parseCondExpr) -----------------------

def parse_cond_expr(j, depth=64):
    if depth <= 0:
        raise ImportError_("condition expression nesting too deep (limit 64)")
    if not isinstance(j, dict):
        raise ImportError_("unrecognized condition expression "
                           "(expected var/tru/fls/not/and/or)")
    if "var" in j:
        v = j["var"]
        if v not in VAR_BIT:
            raise ImportError_(f"unknown condition variable: {v}")
        return ("var", v)
    if "tru" in j:
        if j["tru"] is not True:
            raise ImportError_('{"tru" must be true}')
        return ("tru",)
    if "fls" in j:
        if j["fls"] is not True:
            raise ImportError_('{"fls" must be true}')
        return ("fls",)
    if "not" in j:
        return ("not", parse_cond_expr(j["not"], depth - 1))
    if "and" in j:
        ops = j["and"]
        if not isinstance(ops, list) or len(ops) != 2:
            raise ImportError_('{"and" expects exactly 2 operands}')
        return ("and", parse_cond_expr(ops[0], depth - 1),
                parse_cond_expr(ops[1], depth - 1))
    if "or" in j:
        ops = j["or"]
        if not isinstance(ops, list) or len(ops) != 2:
            raise ImportError_('{"or" expects exactly 2 operands}')
        return ("or", parse_cond_expr(ops[0], depth - 1),
                parse_cond_expr(ops[1], depth - 1))
    if "unknown" in j:
        raise ImportError_("unparseable condition expression recorded by "
                           f"extractor: {j['unknown']}")
    raise ImportError_("unrecognized condition expression "
                       "(expected var/tru/fls/not/and/or)")


def eval_cond_expr(e, state):
    tag = e[0]
    if tag == "var":
        return bool(state & (1 << VAR_BIT[e[1]]))
    if tag == "tru":
        return True
    if tag == "fls":
        return False
    if tag == "not":
        return not eval_cond_expr(e[1], state)
    if tag == "and":
        return eval_cond_expr(e[1], state) and eval_cond_expr(e[2], state)
    if tag == "or":
        return eval_cond_expr(e[1], state) or eval_cond_expr(e[2], state)
    raise AssertionError(tag)


def parse_certainty(s):
    """Mirror JsonImport.parseCertainty: returns (value, unrecognised?)."""
    if s == "high":
        return "high", False
    if s == "moderate":
        return "moderate", False
    if s == "low":
        return "low", False
    if s in ("veryLow", "very-low", "very low"):
        return "very-low", False
    if s == "unknown":
        return "unknown", False
    return "unknown", True


def opt_cond_expr(j, key):
    v = j.get(key)
    if v is None:
        return ("tru",)
    return parse_cond_expr(v)


# --- Recommendation / guideline import (JsonImport.parseRecommendation) -----

def parse_recommendation(j):
    unknowns = []
    try:
        rid = j["id"]
        qids = j["questionIds"]
        population = parse_cond_expr(j["population"])
        intervention = j["intervention"]
        comparator = j.get("comparator")  # None = no comparator (recorded)
        direction = j["direction"]
        if direction not in ("for", "against"):
            raise ImportError_(f"unknown direction: {direction}")
        strength = j["strength"]
        if strength not in ("strong", "conditional"):
            raise ImportError_(f"unknown strength: {strength}")
        certainty, cert_unknown = parse_certainty(j["certainty"])
        if cert_unknown:
            unknowns.append({"recommendation": rid, "field": "certainty",
                             "reason": "unrecognized certainty value: "
                                       f"{j['certainty']}"})
        evidence_ids = j["evidenceIds"]
        exception_reason = j.get("exceptionReason")
        review_record = j.get("reviewRecord")
        contraindications = parse_cond_expr(j["contraindications"])
        priority_over = j["priorityOver"]
        topic = j.get("topic") or ""
        applies_when = opt_cond_expr(j, "appliesWhen")
    except KeyError as e:
        raise ImportError_(f"missing required field: {e}") from e
    return {
        "id": rid, "questionIds": qids, "population": population,
        "intervention": intervention, "comparator": comparator,
        "direction": direction, "strength": strength,
        "certainty": certainty, "evidenceIds": evidence_ids,
        "exceptionReason": exception_reason, "reviewRecord": review_record,
        "contraindications": contraindications, "priorityOver": priority_over,
        "topic": topic, "appliesWhen": applies_when,
    }, unknowns


def parse_guideline(doc, registry, statuses):
    recs_json = doc["recommendations"]
    recs, unknowns = [], []
    for rj in recs_json:
        r, u = parse_recommendation(rj)
        recs.append(r)
        unknowns.extend(u)
    unknowns.extend(doc.get("unknown") or [])
    return {"recommendations": recs, "evidenceRegistry": registry,
            "questionStatuses": statuses}, unknowns


# --- Frozen sources ---------------------------------------------------------

def load_registry(path=DEFAULT_REGISTRY):
    data = json.loads(pathlib.Path(path).read_text())
    return [e["id"] for e in data["entries"]]


def load_questions(path=DEFAULT_QUESTIONS):
    """Frozen question ids + statuses from the MVP sources.

    The Lean driver uses MvpHpv.mvpQuestions (CQ1–CQ3) and
    mvpQuestionStatuses (all Answered). The clinical-questions.md freeze
    lists the same three questions; statuses are recorded here as
    Answered, matching the frozen Lean values. If the frozen sources ever
    gain a deferred question, this must be updated with it (and the Lean
    side too) — a silent default here would be a spec drift.
    """
    return ["CQ1", "CQ2", "CQ3"], [
        {"questionId": q, "status": "answered", "reason": None}
        for q in ("CQ1", "CQ2", "CQ3")]


# --- Checks (Verifier.lean) -------------------------------------------------

def applies(r, state):
    return (eval_cond_expr(r["population"], state)
            and eval_cond_expr(r["appliesWhen"], state)
            and not eval_cond_expr(r["contraindications"], state))


def topic_compatible(a, b):
    return a["topic"] == b["topic"] or a["topic"] == "" or b["topic"] == ""


def conflict_at(a, b, state):
    return (applies(a, state) and applies(b, state)
            and a["direction"] != b["direction"]
            and topic_compatible(a, b)
            and a["id"] not in b["priorityOver"]
            and b["id"] not in a["priorityOver"])


def check_ids_unique(recs):
    ids = [r["id"] for r in recs]
    if len(ids) == len(set(ids)):
        return ("pass",)
    return ("fail", ["R01: recommendation IDs are not unique"])


def check_questions(questions, recs):
    if all(any(q in questions for q in r["questionIds"]) for r in recs):
        return ("pass",)
    return ("fail", ["R02: a recommendation references no frozen "
                     "clinical question"])


def check_intervention(recs):
    ok = all(r["intervention"] != ""
             and (r["comparator"] is None or r["comparator"] != "")
             for r in recs)
    if ok:
        return ("pass",)
    return ("fail", ["R04: a recommendation states no (non-empty) "
                     "intervention or comparator"])


def grade_verdict(r):
    if r["strength"] == "strong" and r["certainty"] in ("low", "very-low"):
        if r["exceptionReason"] is not None and r["reviewRecord"] is not None:
            return ("pass",)
        return ("fail", [f"R07: strong recommendation {r['id']} on "
                         f"{r['certainty']} certainty without a recorded "
                         "exception reason and review record"])
    if r["strength"] == "strong" and r["certainty"] == "unknown":
        return ("pending", [{
            "recommendationId": r["id"], "field": "certainty",
            "resolvesTo": "Low/VeryLow → fail unless an exception reason "
                          "and a review record are present; "
                          "High/Moderate → pass"}])
    return ("pass",)


def check_grade(recs):
    v = ("pass",)
    for r in recs:
        v = combine(v, grade_verdict(r))
    return v


def check_refs(g):
    registry = g["evidenceRegistry"]
    if all(e in registry for r in g["recommendations"]
           for e in r["evidenceIds"]):
        return ("pass",)
    return ("fail", ["R08: a cited evidence ID is not in the registry"])


def check_conflicts(g):
    recs = g["recommendations"]
    for i, a in enumerate(recs):
        for b in recs[i + 1:]:
            if any(conflict_at(a, b, s) for s in range(256)):
                return ("fail", ["R09: conflicting recommendations found"])
    return ("pass",)


def check_answer_status(questions, g):
    statuses = g["questionStatuses"]
    for q in questions:
        ok = any(s["questionId"] == q
                 and (s["status"] == "answered"
                      or (s["status"] == "deferred"
                          and s.get("reason")))
                 for s in statuses)
        if not ok:
            return ("fail", ["R10: a frozen clinical question has no "
                             "recorded answer status (answered, or deferred "
                             "with a reason)"])
    return ("pass",)


def combine(v1, v2):
    if v1[0] == "fail":
        if v2[0] == "fail":
            return ("fail", v1[1] + v2[1])
        return v1
    if v2[0] == "fail":
        return v2
    if v1[0] == "pending":
        if v2[0] == "pending":
            return ("pending", v1[1] + v2[1])
        return v1
    if v2[0] == "pending":
        return v2
    return ("pass",)


def verify(questions, g):
    v = check_ids_unique(g["recommendations"])
    v = combine(v, check_questions(questions, g["recommendations"]))
    v = combine(v, check_intervention(g["recommendations"]))
    v = combine(v, check_grade(g["recommendations"]))
    v = combine(v, check_refs(g))
    v = combine(v, check_conflicts(g))
    v = combine(v, check_answer_status(questions, g))
    return v


def verdict_str(v):
    if v[0] == "pass":
        return "pass"
    if v[0] == "fail":
        return "fail [" + "; ".join(v[1]) + "]"
    items = "; ".join(
        f"{i['recommendationId']}:{i['field']} → {i['resolvesTo']}"
        for i in v[1])
    return f"pending [{items}]"


def normalise(verdict):
    """Map a verdict string to the benchmark.jsonl expected form."""
    if verdict == "pass":
        return "pass"
    if verdict.startswith("fail ["):
        for req in ("R01", "R02", "R04", "R07", "R08", "R09", "R10"):
            if f"{req}:" in verdict:
                return f"fail:{req}"
        return "fail:?"
    if verdict.startswith("pending ["):
        return "pending:R07"
    return "?"


# --- Entry points ------------------------------------------------------------

def run_case(path, registry, questions, statuses):
    doc = json.loads(pathlib.Path(path).read_text())
    g, unknowns = parse_guideline(doc, registry, statuses)
    return verify(questions, g), len(unknowns)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("case", nargs="?",
                    help="guideline IR JSON file to check")
    ap.add_argument("--registry", default=str(DEFAULT_REGISTRY),
                    help="evidence registry JSON (default: frozen MVP)")
    ap.add_argument("--benchmark", action="store_true",
                    help="run all cases in benchmarks/benchmark.jsonl")
    args = ap.parse_args(argv)
    registry = load_registry(args.registry)
    questions, statuses = load_questions()
    if args.benchmark:
        jsonl = ROOT / "benchmarks" / "benchmark.jsonl"
        cases = [json.loads(l) for l in jsonl.read_text().splitlines()
                 if l.strip()]
        rows, failures = [], 0
        for c in cases:
            path = ROOT / "benchmarks" / c["file"]
            try:
                v, n_unknown = run_case(path, registry, questions, statuses)
                actual = normalise(verdict_str(v))
            except ImportError_ as e:
                actual = "import-error"
                v, n_unknown = None, None
            ok = actual == c["expected_verdict"]
            if not ok:
                failures += 1
            rows.append((c["id"], c["category"], c["expected_verdict"],
                         actual, "OK" if ok else "MISMATCH",
                         c["detected"]))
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
    if not args.case:
        ap.error("a case JSON file is required (or --benchmark)")
    try:
        v, n_unknown = run_case(args.case, registry, questions, statuses)
    except ImportError_ as e:
        print(f"IMPORT-ERROR: {e}")
        return 1
    except (json.JSONDecodeError, KeyError) as e:
        print(f"JSON parse error: {e}", file=sys.stderr)
        return 2
    print(f"VERDICT: {verdict_str(v)}")
    print(f"UNKNOWN: {n_unknown}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
