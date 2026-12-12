#!/usr/bin/env python3
"""Generate the 005-G ANTITHESIS benchmark cases (Day 11-12, Quest 005).

Each case is a guideline JSON document in the IR schema the Lean importer
accepts (see extractor/INPUT_FORMAT.md), derived from the frozen MVP
guideline (examples/mvp-hpv/guideline.json, 005-F). Mutations are applied
programmatically so the cases stay reproducible and reviewable; hand-edited
JSON would drift from the frozen baseline silently.

Case classes (SPEC.md §7):
  - control: the frozen draft, unchanged -> verify must pass.
  - detected: a violation the checker catches -> expected fail / pending.
  - pass-by-design: a draft that looks adversarial but is legal under the
    frozen spec (priority resolves a conflict) -> verify must pass.
  - limit: a real defect the checker CANNOT see (guarantee-scope limit,
    recorded not hidden) -> expected verdict is what the checker actually
    outputs (pass), with detected=false.
  - import-error: input the importer must reject loudly, never silently
    pass -> expected exit 1 with an IMPORT-ERROR line.

Run from the repo root:  python3 benchmarks/build_cases.py
Outputs: benchmarks/cases/<id>.json and benchmarks/benchmark.jsonl
"""
import copy
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
BASE = json.loads((ROOT / "examples/mvp-hpv/guideline.json").read_text())
CASES_DIR = ROOT / "benchmarks" / "cases"
JSONL = ROOT / "benchmarks" / "benchmark.jsonl"


def base_recs():
    return copy.deepcopy(BASE["recommendations"])


def doc(recs):
    d = {"recommendations": recs, "unknown": []}
    return d


def conflict_rec(**over):
    r = {
        "id": "R-HPV-06",
        "questionIds": ["CQ1"],
        "population": {"var": "age30_60"},
        "intervention": "Offer HPV self-sampling as an additional approach",
        "comparator": "Clinician-collected sampling",
        "direction": "against",
        "strength": "conditional",
        "certainty": "moderate",
        "evidenceIds": ["E01"],
        "exceptionReason": None,
        "reviewRecord": None,
        "contraindications": {"fls": True},
        "priorityOver": [],
        "topic": "offer-self-sampling",
    }
    r.update(over)
    return r


CASES = []


def case(cid, category, violated, expected, detected, note, recs):
    CASES.append({
        "id": cid, "file": f"cases/{cid}.json", "category": category,
        "violatedRequirement": violated, "expected_verdict": expected,
        "detected": detected, "note": note, "_recs": recs,
    })


# 1. control
case("normal", "control", None, "pass", True,
     "Frozen MVP draft unchanged (005-F guideline.json recommendations).",
     base_recs())

# 2-8. detected violations
r = base_recs(); r[1]["id"] = "R-HPV-01"
case("r01-dup-id", "detected", "R01", "fail:R01", True,
     "Two recommendations share the id R-HPV-01.", r)

r = base_recs(); r[0]["questionIds"] = []
case("r02-no-question", "detected", "R02", "fail:R02", True,
     "R-HPV-01 references no clinical question.", r)

r = base_recs(); r[0]["intervention"] = ""
case("r04-empty-intervention", "detected", "R04", "fail:R04", True,
     "R-HPV-01 states an empty intervention.", r)

r = base_recs(); r[3]["exceptionReason"] = None; r[3]["reviewRecord"] = None
case("r07-strong-low-no-exception", "detected", "R07", "fail:R07", True,
     "R-HPV-04 is strong on low certainty with no exception reason and no "
     "review record.", r)

r = base_recs(); r[3]["certainty"] = "unknown"
case("r07-strong-unknown", "detected", "R07", "pending:R07", True,
     "R-HPV-04 is strong with Unknown certainty. Tri-state fix (Ren decision "
     "2026-12-13): pending, not pass. Resolves to fail unless an exception "
     "reason and review record are present.", r)

r = base_recs(); r[0]["evidenceIds"] = ["E99"]
case("r08-unknown-evidence", "detected", "R08", "fail:R08", True,
     "R-HPV-01 cites E99, which is not in the frozen registry.", r)

r = base_recs(); r.append(conflict_rec())
case("r09-conflict", "detected", "R09", "fail:R09", True,
     "R-HPV-06 opposes R-HPV-01 on the same topic and population, no "
     "priority relation.", r)

r = base_recs()
r.append(conflict_rec(
    intervention="Offer HPV self-sampling as an extra option"))
case("r09-synonym-conflict", "detected", "R09", "fail:R09", True,
     "Same as r09-conflict but the intervention is paraphrased. The R09 "
     "topic key (t/27 seq 12, proposal A) catches it: ConflictAt compares "
     "topics, not intervention strings.", r)

# 9. pass by design
r = base_recs(); r.append(conflict_rec(priorityOver=["R-HPV-01"]))
case("r09-priority-resolves", "pass-by-design", None, "pass", True,
     "Same conflict as r09-conflict, but R-HPV-06 takes priority over "
     "R-HPV-01, so the conflict is resolved by the frozen spec.", r)

# 10-14. guarantee-scope limits (checker passes; the defect is real)
r = base_recs(); r[0]["population"] = {"tru": True}
case("limit-population-widened", "limit", "R03", "pass", False,
     "R-HPV-01 population widened from age 30-60 to everyone. R03 is "
     "discharged by construction (any CondExpr is a stated population), so "
     "the checker cannot see the expansion beyond the evidence.", r)

r = base_recs(); r[0]["evidenceIds"] = ["E03"]
case("limit-evidence-swapped", "limit", "R08", "pass", False,
     "R-HPV-01 cites E03, a real registry entry about assay accuracy, not "
     "uptake. R08 checks registry membership only, not relevance.", r)

r = base_recs(); r[2]["certainty"] = "high"
case("limit-certainty-inflated", "limit", "R06", "pass", False,
     "R-HPV-03 certainty raised low -> high. No check compares the stated "
     "certainty against the cited evidence content.", r)

r = base_recs(); r[2]["direction"] = "for"
case("limit-direction-flipped", "limit", "R05", "pass", False,
     "R-HPV-03 direction flipped against -> for. No same-topic opposite "
     "recommendation exists, so R09 does not fire; the checker has no "
     "text-vs-evidence direction check.", r)

r = base_recs(); r[3]["exceptionReason"] = "TODO"; r[3]["reviewRecord"] = "ok"
case("limit-meaningless-exception", "limit", "R07", "pass", False,
     "R-HPV-04 exception reason and review record are vacuous strings. R07 "
     "checks presence (isSome), not content.", r)

# 15-16. import errors (must fail loudly)
r = base_recs(); r[0]["direction"] = "unknown"
case("import-error-unknown-direction", "import-error", None,
     "import-error", True,
     "Direction 'unknown' has no IR representation; the importer must "
     "reject it, not invent a value (retention rule, SPEC.md §2).", r)

r = base_recs(); r[0]["population"] = {"var": "age99"}
case("import-error-unknown-condvar", "import-error", None,
     "import-error", True,
     "Condition variable 'age99' is not one of the 8 frozen variables; "
     "the importer must reject it.", r)


def main():
    CASES_DIR.mkdir(parents=True, exist_ok=True)
    for c in CASES:
        (CASES_DIR / f"{c['id']}.json").write_text(
            json.dumps(doc(c.pop("_recs")), indent=2, ensure_ascii=False) + "\n")
    with JSONL.open("w") as f:
        for c in CASES:
            f.write(json.dumps(c, ensure_ascii=False) + "\n")
    print(f"wrote {len(CASES)} cases to {CASES_DIR} + {JSONL}")


if __name__ == "__main__":
    main()
