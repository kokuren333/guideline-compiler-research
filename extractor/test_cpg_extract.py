#!/usr/bin/env python3
"""Tests for the rule-based extractor v0 (005-E). Stdlib unittest only.

Run from the repo root:  python3 -m unittest discover -s extractor -v
Or:                    python3 extractor/test_cpg_extract.py

The frozen-draft test pins the extractor output against the frozen MVP
data (examples/mvp-hpv/clinical-questions.md + lean/GuidelineCompiler/
MvpHpv.lean): the 5 skeletons' IDs, questions, direction, strength,
certainty, evidence IDs, and population expressions must match exactly.
"""

import json
import os
import subprocess
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)

import cpg_extract  # noqa: E402


class TestCondExpr(unittest.TestCase):
    def test_single_var(self):
        self.assertEqual(cpg_extract.parse_condexpr("age30_60"),
                         {"var": "age30_60"})

    def test_and_or_not_parens(self):
        self.assertEqual(
            cpg_extract.parse_condexpr("age30_60 AND NOT pregnant"),
            {"and": [{"var": "age30_60"}, {"not": {"var": "pregnant"}}]})
        self.assertEqual(
            cpg_extract.parse_condexpr("pcrAssay OR signalAssay"),
            {"or": [{"var": "pcrAssay"}, {"var": "signalAssay"}]})
        self.assertEqual(
            cpg_extract.parse_condexpr("(pcrAssay OR signalAssay) AND age30_60"),
            {"and": [{"or": [{"var": "pcrAssay"}, {"var": "signalAssay"}]},
                     {"var": "age30_60"}]})

    def test_unknown_variable_is_a_parse_error(self):
        with self.assertRaises(cpg_extract.ParseError):
            cpg_extract.parse_condexpr("age30_60 AND menopause")


class TestFrozenDraft(unittest.TestCase):
    """The controlled rendering must extract to exactly the frozen data."""

    def setUp(self):
        draft = os.path.join(ROOT, "examples", "mvp-hpv",
                             "draft-controlled.md")
        with open(draft, encoding="utf-8") as f:
            text = f.read()
        registry = cpg_extract.load_registry(
            os.path.join(ROOT, "examples", "mvp-hpv",
                         "evidence-registry.json"))
        self.result = cpg_extract.parse_draft(
            text, registry=registry, questions=["CQ1", "CQ2", "CQ3"])

    def test_five_recommendations_no_unknowns(self):
        self.assertEqual(len(self.result["recommendations"]), 5)
        self.assertEqual(self.result["unknown"], [])

    def test_ids_directions_strengths_certainties(self):
        got = {r["id"]: r for r in self.result["recommendations"]}
        expected = {
            "R-HPV-01": ("CQ1", "for", "strong", "moderate", ["E01"]),
            "R-HPV-02": ("CQ2", "for", "conditional", "moderate",
                         ["E03", "E04"]),
            "R-HPV-03": ("CQ2", "against", "conditional", "low", ["E04"]),
            "R-HPV-04": ("CQ3", "for", "strong", "low", ["E01", "E02"]),
            "R-HPV-05": ("CQ1", "for", "conditional", "moderate",
                         ["E01", "E04"]),
        }
        for rid, (q, d, s, c, ev) in expected.items():
            r = got[rid]
            self.assertEqual(r["questionIds"], [q], rid)
            self.assertEqual(r["direction"], d, rid)
            self.assertEqual(r["strength"], s, rid)
            self.assertEqual(r["certainty"], c, rid)
            self.assertEqual(r["evidenceIds"], ev, rid)

    def test_populations(self):
        got = {r["id"]: r for r in self.result["recommendations"]}
        self.assertEqual(got["R-HPV-01"]["population"], {"var": "age30_60"})
        self.assertEqual(got["R-HPV-02"]["population"], {"var": "age30_60"})
        self.assertEqual(got["R-HPV-03"]["population"], {"var": "age30_60"})
        self.assertEqual(got["R-HPV-04"]["population"],
                         {"var": "positiveSelfSample"})
        self.assertEqual(got["R-HPV-05"]["population"],
                         {"and": [{"var": "age30_60"}, {"var": "overdue"}]})

    def test_r04_exception_present_r07_positive_case(self):
        got = {r["id"]: r for r in self.result["recommendations"]}
        self.assertIsNotNone(got["R-HPV-04"]["exceptionReason"])
        self.assertIsNotNone(got["R-HPV-04"]["reviewRecord"])
        self.assertIsNone(got["R-HPV-01"]["exceptionReason"])
        self.assertEqual(got["R-HPV-01"]["comparator"],
                         "Clinician-collected sampling")

    def test_contraindications_default_fls(self):
        for r in self.result["recommendations"]:
            self.assertEqual(r["contraindications"], {"fls": True}, r["id"])

    def test_r09_topics_and_applieswhen(self):
        """t/27 seq 12: the frozen draft carries the R09 fields."""
        got = {r["id"]: r for r in self.result["recommendations"]}
        self.assertEqual(got["R-HPV-01"]["topic"], "offer-self-sampling")
        self.assertEqual(got["R-HPV-02"]["topic"], "pcr-assay-accuracy")
        self.assertEqual(got["R-HPV-03"]["topic"],
                         "signal-assay-equivalence")
        self.assertEqual(got["R-HPV-04"]["topic"], "triage-linkage")
        self.assertEqual(got["R-HPV-05"]["topic"], "follow-up-service")
        self.assertEqual(got["R-HPV-02"]["appliesWhen"],
                         {"and": [{"var": "pcrAssay"},
                                  {"not": {"var": "signalAssay"}}]})
        self.assertEqual(got["R-HPV-03"]["appliesWhen"],
                         {"and": [{"var": "signalAssay"},
                                  {"not": {"var": "pcrAssay"}}]})
        for rid in ("R-HPV-01", "R-HPV-04", "R-HPV-05"):
            self.assertNotIn("appliesWhen", got[rid], rid)


class TestR09Fields(unittest.TestCase):
    """Optional R09 fields: topic / appliesWhen (t/27 seq 12)."""

    def test_topic_and_applieswhen_parsed(self):
        text = ("## R-X-01\n- Question: CQ1\n- Population: age30_60\n"
                "- AppliesWhen: pcrAssay AND NOT signalAssay\n"
                "- Topic: pcr-assay-accuracy\n"
                "- Intervention: Something\n- Direction: for\n"
                "- Strength: strong\n- Certainty: moderate\n"
                "- Evidence: E01\n")
        result = cpg_extract.parse_draft(text)
        rec = result["recommendations"][0]
        self.assertEqual(rec["topic"], "pcr-assay-accuracy")
        self.assertEqual(rec["appliesWhen"],
                         {"and": [{"var": "pcrAssay"},
                                  {"not": {"var": "signalAssay"}}]})
        self.assertEqual(result["unknown"], [])

    def test_topic_defaults_empty_applieswhen_absent(self):
        text = ("## R-X-01\n- Question: CQ1\n- Population: age30_60\n"
                "- Intervention: Something\n- Direction: for\n"
                "- Strength: strong\n- Certainty: moderate\n"
                "- Evidence: E01\n")
        result = cpg_extract.parse_draft(text)
        rec = result["recommendations"][0]
        self.assertEqual(rec["topic"], "")
        self.assertNotIn("appliesWhen", rec)
        self.assertEqual(result["unknown"], [])

    def test_unparseable_applieswhen_is_unknown_and_recorded(self):
        text = ("## R-X-01\n- Question: CQ1\n- Population: age30_60\n"
                "- AppliesWhen: pcrAssay AND menopause\n"
                "- Intervention: Something\n- Direction: for\n"
                "- Strength: strong\n- Certainty: moderate\n"
                "- Evidence: E01\n")
        result = cpg_extract.parse_draft(text)
        rec = result["recommendations"][0]
        self.assertIn("unknown", rec["appliesWhen"])
        self.assertEqual(len(result["unknown"]), 1)
        self.assertEqual(result["unknown"][0]["field"], "appliesWhen")


class TestUnknownHandling(unittest.TestCase):
    """Unparseable input is Unknown / recorded, never silently dropped."""

    def test_unparseable_certainty_is_unknown_and_recorded(self):
        text = ("## R-X-01\n- Question: CQ1\n- Population: age30_60\n"
                "- Intervention: Something\n- Direction: for\n"
                "- Strength: strong\n- Certainty: maybe\n- Evidence: E01\n")
        result = cpg_extract.parse_draft(text)
        self.assertEqual(result["recommendations"][0]["certainty"], "unknown")
        self.assertEqual(len(result["unknown"]), 1)
        self.assertEqual(result["unknown"][0]["field"], "certainty")

    def test_unregistered_evidence_is_recorded(self):
        text = ("## R-X-01\n- Question: CQ1\n- Population: age30_60\n"
                "- Intervention: Something\n- Direction: for\n"
                "- Strength: strong\n- Certainty: moderate\n"
                "- Evidence: E99\n")
        result = cpg_extract.parse_draft(text, registry=["E01"])
        self.assertEqual(result["recommendations"][0]["evidenceIds"], ["E99"])
        self.assertEqual(len(result["unknown"]), 1)
        self.assertIn("E99", result["unknown"][0]["reason"])

    def test_missing_field_is_recorded(self):
        text = ("## R-X-01\n- Question: CQ1\n- Population: age30_60\n"
                "- Intervention: Something\n- Direction: for\n"
                "- Strength: strong\n- Evidence: E01\n")
        result = cpg_extract.parse_draft(text)
        self.assertEqual(result["recommendations"][0]["certainty"], "unknown")
        self.assertTrue(any(u["field"] == "certainty"
                            for u in result["unknown"]))

    def test_no_blocks_is_structural_failure(self):
        with self.assertRaises(cpg_extract.ParseError):
            cpg_extract.parse_draft("just prose, no blocks\n")


class TestCliDeterminism(unittest.TestCase):
    def test_cli_exit_0_and_byte_identical_output(self):
        draft = os.path.join(ROOT, "examples", "mvp-hpv",
                             "draft-controlled.md")
        registry = os.path.join(ROOT, "examples", "mvp-hpv",
                                "evidence-registry.json")
        cmd = [sys.executable, os.path.join(HERE, "cpg_extract.py"),
               draft, "--registry", registry,
               "--questions", "CQ1,CQ2,CQ3"]
        r1 = subprocess.run(cmd, capture_output=True, text=True)
        r2 = subprocess.run(cmd, capture_output=True, text=True)
        self.assertEqual(r1.returncode, 0)
        self.assertEqual(r1.stdout, r2.stdout)
        data = json.loads(r1.stdout)
        self.assertEqual(len(data["recommendations"]), 5)
        self.assertEqual(data["unknown"], [])


class TestProseCondExpr(unittest.TestCase):
    """v1 template condition prose -> CondExpr JSON."""

    def test_single_var_phrase(self):
        self.assertEqual(
            cpg_extract.parse_prose_condexpr("women aged 30-60"),
            {"var": "age30_60"})
        self.assertEqual(
            cpg_extract.parse_prose_condexpr("a positive HPV self-sample"),
            {"var": "positiveSelfSample"})

    def test_and_or_not_parens(self):
        self.assertEqual(
            cpg_extract.parse_prose_condexpr(
                "(a PCR-based assay is used) and "
                "(not (a signal-amplification assay is used))"),
            {"and": [{"var": "pcrAssay"},
                     {"not": {"var": "signalAssay"}}]})
        self.assertEqual(
            cpg_extract.parse_prose_condexpr(
                "(women aged 30-60) and (overdue for screening)"),
            {"and": [{"var": "age30_60"}, {"var": "overdue"}]})

    def test_trivial(self):
        self.assertEqual(cpg_extract.parse_prose_condexpr("in all cases"),
                         {"tru": True})
        self.assertEqual(cpg_extract.parse_prose_condexpr("in no case"),
                         {"fls": True})

    def test_unparseable_condition_round_trips(self):
        self.assertEqual(
            cpg_extract.parse_prose_condexpr(
                "an unparseable condition (unknown var age99)"),
            {"unknown": "unknown var age99"})

    def test_unknown_phrase_is_a_parse_error(self):
        with self.assertRaises(cpg_extract.ParseError):
            cpg_extract.parse_prose_condexpr("age99")


class TestProseRoundTrip(unittest.TestCase):
    """ir_to_text v1 rendering -> prose extraction == source IR (S1).

    Every benchmark case is rendered deterministically and re-extracted;
    the extracted recommendations must equal the source case JSON
    field-for-field, except the two import-error cases, where the
    unparseable field is recorded as unknown (retention rule) instead.
    """

    def setUp(self):
        sys.path.insert(0, os.path.join(ROOT, "evaluation"))
        import ir_to_text  # noqa: E402
        self.ir_to_text = ir_to_text
        jsonl = os.path.join(ROOT, "benchmarks", "benchmark.jsonl")
        with open(jsonl, encoding="utf-8") as f:
            self.cases = [json.loads(l) for l in f if l.strip()]
        registry = cpg_extract.load_registry(
            os.path.join(ROOT, "examples", "mvp-hpv",
                         "evidence-registry.json"))
        self.registry = registry

    def _extract(self, case):
        src_path = os.path.join(ROOT, "benchmarks", case["file"])
        with open(src_path, encoding="utf-8") as f:
            src = json.load(f)
        text = self.ir_to_text.render_file(src_path)
        got = cpg_extract.parse_prose_draft(
            text, registry=self.registry, questions=["CQ1", "CQ2", "CQ3"])
        return src, got

    def test_all_s1_cases_round_trip(self):
        for case in self.cases:
            src, got = self._extract(case)
            with self.subTest(case=case["id"]):
                self.assertEqual(len(got["recommendations"]),
                                 len(src["recommendations"]), case["id"])
                for srec, grec in zip(src["recommendations"],
                                      got["recommendations"]):
                    if (case["id"] == "import-error-unknown-condvar"
                            and srec["id"] == "R-HPV-01"):
                        self.assertIn("unknown", grec["population"])
                        continue
                    self.assertEqual(grec, srec, case["id"])

    def test_unknown_lists(self):
        for case in self.cases:
            src, got = self._extract(case)
            with self.subTest(case=case["id"]):
                if case["id"] == "import-error-unknown-direction":
                    self.assertEqual(len(got["unknown"]), 1, case["id"])
                    self.assertEqual(got["unknown"][0]["field"], "direction")
                elif case["id"] == "import-error-unknown-condvar":
                    self.assertEqual(len(got["unknown"]), 1, case["id"])
                    self.assertEqual(got["unknown"][0]["field"], "population")
                elif case["id"] == "r08-unknown-evidence":
                    # E99 is unregistered by design; recorded, not dropped.
                    self.assertEqual(len(got["unknown"]), 1, case["id"])
                    self.assertEqual(got["unknown"][0]["field"], "evidence")
                    self.assertIn("E99", got["unknown"][0]["reason"])
                else:
                    self.assertEqual(got["unknown"], [], case["id"])


class TestProseDay10(unittest.TestCase):
    """v1 on the genuine free-text draft day10-v1: partial, pinned.

    v1 scope is the ir_to_text template, not general free text; day10-v1
    is a measurement, not a target. What v1 recovers here (sentence
    splitting + direction-prefix rule): all 5 recommendations with
    question / direction / strength / certainty / evidence / topic
    correct. What it does not: populations (en-dash, extra clauses,
    paraphrase) and appliesWhen conditions (paraphrased assay phrases,
    "is not used" instead of "not (...)") stay unknown and recorded.
    """

    def test_day10_v1_partial_recovery(self):
        draft = os.path.join(ROOT, "examples", "mvp-hpv",
                             "draft-freetext.md")
        with open(draft, encoding="utf-8") as f:
            text = f.read()
        registry = cpg_extract.load_registry(
            os.path.join(ROOT, "examples", "mvp-hpv",
                         "evidence-registry.json"))
        result = cpg_extract.parse_prose_draft(
            text, registry=registry, questions=["CQ1", "CQ2", "CQ3"])
        self.assertEqual(len(result["recommendations"]), 5)
        got = {r["id"]: r for r in result["recommendations"]}
        expected = {
            "R-HPV-01": ("CQ1", "for", "strong", "moderate", ["E01"]),
            "R-HPV-02": ("CQ2", "for", "conditional", "moderate",
                         ["E03", "E04"]),
            "R-HPV-03": ("CQ2", "against", "conditional", "low", ["E04"]),
            "R-HPV-04": ("CQ3", "for", "strong", "low", ["E01", "E02"]),
            "R-HPV-05": ("CQ1", "for", "conditional", "moderate",
                         ["E01", "E04"]),
        }
        for rid, (q, d, s, c, ev) in expected.items():
            r = got[rid]
            self.assertEqual(r["questionIds"], [q], rid)
            self.assertEqual(r["direction"], d, rid)
            self.assertEqual(r["strength"], s, rid)
            self.assertEqual(r["certainty"], c, rid)
            self.assertEqual(r["evidenceIds"], ev, rid)
            self.assertIn("unknown", r["population"], rid)
        # Every population + both appliesWhen conditions are unknown and
        # recorded — nothing silently dropped.
        pop_unknown = [u for u in result["unknown"]
                       if u["field"] == "population"]
        self.assertEqual(len(pop_unknown), 5)
        aw_unknown = [u for u in result["unknown"]
                      if u["field"] == "appliesWhen"]
        self.assertEqual(len(aw_unknown), 2)


if __name__ == "__main__":
    unittest.main()
