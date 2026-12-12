#!/usr/bin/env python3
"""Rule-based extractor, v0 — Quest 005 "Guideline Compiler", Day 8-9 (005-E).

Controlled Markdown draft -> Guideline IR JSON (see extractor/INPUT_FORMAT.md
for the input format and lean/GuidelineCompiler/GuidelineIR.lean for the IR
JSON mapping). Mode A arm (SPEC.md section 6): an extractor for the verifier,
not a judge of medical truth.

Reproducibility: Python 3 standard library only, no randomness,
single-threaded, fixed output field order. Same input -> byte-identical
output. Tested with Python 3.12.3.

Unknown handling (retention rule, SPEC.md section 2): nothing is silently
dropped. An unparseable value is emitted as "unknown" (certainty) or
recorded in the top-level "unknown" list with recommendation ID and field
name. Exit 0 on a successful parse (even with unknowns); exit 1 only on
structural failure (unreadable file, no recommendation block found).

Usage:
    python3 cpg_extract.py <draft.md> [--registry evidence-registry.json]
        [--questions CQ1,CQ2,CQ3]
"""

import argparse
import json
import re
import sys

FROZEN_VARS = {
    "age30_60", "pregnant", "livingWithHIV", "overdue",
    "selfSampleOffered", "pcrAssay", "signalAssay", "positiveSelfSample",
}

DIRECTIONS = {"for": "for", "against": "against"}
STRENGTHS = {"strong": "strong", "conditional": "conditional"}
CERTAINTIES = {
    "high": "high", "moderate": "moderate", "low": "low",
    "verylow": "veryLow", "very-low": "veryLow", "very low": "veryLow",
    "unknown": "unknown",
}

FIELD_KEYS = {
    "question": "questionIds",
    "population": "population",
    "intervention": "intervention",
    "comparator": "comparator",
    "direction": "direction",
    "strength": "strength",
    "certainty": "certainty",
    "evidence": "evidenceIds",
    "exception": "exceptionReason",
    "review": "reviewRecord",
    "contraindications": "contraindications",
    "topic": "topic",
    "applieswhen": "appliesWhen",
}

REQUIRED_FIELDS = ("question", "population", "intervention",
                   "direction", "strength", "certainty", "evidence")


class ParseError(Exception):
    """A value that cannot be parsed. Recorded as unknown, never dropped."""


# --- condition expressions: tokenizer + recursive descent -------------

_TOKEN_RE = re.compile(r"\s*(\(|\)|[A-Za-z_][A-Za-z0-9_]*)")


def _tokenize(text):
    tokens, pos = [], 0
    while pos < len(text):
        m = _TOKEN_RE.match(text, pos)
        if not m:
            raise ParseError("cannot tokenize %r at position %d" % (text, pos))
        tokens.append(m.group(1))
        pos = m.end()
    return tokens


def _parse_condexpr_tokens(tokens):
    """expr := or_expr; or_expr := and_expr ("OR" and_expr)*; etc."""
    pos = [0]

    def peek():
        return tokens[pos[0]] if pos[0] < len(tokens) else None

    def parse_or():
        node = parse_and()
        while peek() and peek().upper() == "OR":
            pos[0] += 1
            node = {"or": [node, parse_and()]}
        return node

    def parse_and():
        node = parse_unary()
        while peek() and peek().upper() == "AND":
            pos[0] += 1
            node = {"and": [node, parse_unary()]}
        return node

    def parse_unary():
        tok = peek()
        if tok is not None and tok.upper() == "NOT":
            pos[0] += 1
            return {"not": parse_unary()}
        if tok == "(":
            pos[0] += 1
            node = parse_or()
            if peek() != ")":
                raise ParseError("missing closing parenthesis")
            pos[0] += 1
            return node
        if tok is None:
            raise ParseError("unexpected end of condition expression")
        if tok.upper() == "TRUE":
            pos[0] += 1
            return {"tru": True}
        if tok.upper() == "FALSE":
            pos[0] += 1
            return {"fls": True}
        if tok in FROZEN_VARS:
            pos[0] += 1
            return {"var": tok}
        raise ParseError("unknown condition variable %r" % tok)

    node = parse_or()
    if pos[0] != len(tokens):
        raise ParseError("trailing tokens %r" % tokens[pos[0]:])
    return node


def parse_condexpr(text):
    """Parse a condition expression to CondExpr JSON. Raises ParseError."""
    return _parse_condexpr_tokens(_tokenize(text.strip()))


# --- draft parsing -------------------------------------------------------

_BLOCK_RE = re.compile(r"^##\s+(\S+)\s*$", re.MULTILINE)
_FIELD_RE = re.compile(r"^-\s+([A-Za-z]+)\s*:\s*(.*?)\s*$")


def _split_list(value):
    return [item.strip() for item in value.split(",") if item.strip()]


def _optional_text(value):
    value = value.strip()
    return None if value in ("", "-", "none", "None") else value


def parse_block(rec_id, lines, registry, questions):
    """Parse one recommendation block. Returns (record, unknowns)."""
    fields, unknowns = {}, []
    for line in lines:
        m = _FIELD_RE.match(line)
        if not m:
            continue
        key = m.group(1).lower()
        if key in FIELD_KEYS:
            fields[key] = m.group(2).strip()
    for req in REQUIRED_FIELDS:
        if req not in fields:
            unknowns.append({"recommendation": rec_id, "field": req,
                             "reason": "missing required field"})
    record = {"id": rec_id}

    # questionIds
    if "question" in fields:
        qs = _split_list(fields["question"])
        record["questionIds"] = qs
        if questions is not None:
            for q in qs:
                if q not in questions:
                    unknowns.append({"recommendation": rec_id,
                                     "field": "question",
                                     "reason": "unknown clinical question %r" % q})
    else:
        record["questionIds"] = []

    # population (CondExpr JSON)
    if "population" in fields:
        try:
            record["population"] = parse_condexpr(fields["population"])
        except ParseError as e:
            record["population"] = {"unknown": str(e)}
            unknowns.append({"recommendation": rec_id, "field": "population",
                             "reason": str(e)})
    else:
        record["population"] = {"unknown": "missing required field"}

    record["intervention"] = fields.get("intervention", "")
    record["comparator"] = _optional_text(fields.get("comparator", "-"))

    # direction / strength: closed vocabularies; anything else is recorded
    for field, vocab in (("direction", DIRECTIONS), ("strength", STRENGTHS)):
        raw = fields.get(field, "")
        if raw.lower() in vocab:
            record[field] = vocab[raw.lower()]
        else:
            record[field] = "unknown"
            unknowns.append({"recommendation": rec_id, "field": field,
                             "reason": "unparseable value %r" % raw})

    # certainty: unparseable -> "unknown" (retention rule, never a failure)
    raw_cert = fields.get("certainty", "")
    if raw_cert.lower() in CERTAINTIES:
        record["certainty"] = CERTAINTIES[raw_cert.lower()]
    else:
        record["certainty"] = "unknown"
        unknowns.append({"recommendation": rec_id, "field": "certainty",
                         "reason": "unparseable value %r" % raw_cert})

    # evidenceIds
    if "evidence" in fields:
        evs = _split_list(fields["evidence"])
        record["evidenceIds"] = evs
        if registry is not None:
            for e in evs:
                if e not in registry:
                    unknowns.append({"recommendation": rec_id,
                                     "field": "evidence",
                                     "reason": "unregistered evidence ID %r" % e})
    else:
        record["evidenceIds"] = []

    record["exceptionReason"] = _optional_text(fields.get("exception", "-"))
    record["reviewRecord"] = _optional_text(fields.get("review", "-"))

    # contraindications (CondExpr JSON; "none" = fls)
    raw_contra = fields.get("contraindications", "none")
    if raw_contra.strip().lower() in ("none", "-", ""):
        record["contraindications"] = {"fls": True}
    else:
        try:
            record["contraindications"] = parse_condexpr(raw_contra)
        except ParseError as e:
            record["contraindications"] = {"unknown": str(e)}
            unknowns.append({"recommendation": rec_id,
                             "field": "contraindications", "reason": str(e)})

    record["priorityOver"] = []

    # R09 (t/27 seq 12): optional intervention-identity key and extra
    # applicability condition. Topic is emitted always ("" = unkeyed,
    # conservative: may conflict with anything); appliesWhen is emitted
    # only when the draft states one (the Lean importer defaults an
    # absent field to {"tru": true}).
    record["topic"] = fields.get("topic", "").strip()
    if "applieswhen" in fields:
        try:
            record["appliesWhen"] = parse_condexpr(fields["applieswhen"])
        except ParseError as e:
            record["appliesWhen"] = {"unknown": str(e)}
            unknowns.append({"recommendation": rec_id,
                             "field": "appliesWhen", "reason": str(e)})
    return record, unknowns


def parse_draft(text, registry=None, questions=None):
    """Parse a whole controlled draft. Returns the IR JSON dict."""
    matches = list(_BLOCK_RE.finditer(text))
    if not matches:
        raise ParseError("no recommendation block (## <ID>) found")
    recommendations, unknowns = [], []
    for i, m in enumerate(matches):
        start, end = m.end(), (matches[i + 1].start() if i + 1 < len(matches)
                               else len(text))
        lines = text[start:end].splitlines()
        record, block_unknowns = parse_block(m.group(1), lines,
                                             registry, questions)
        recommendations.append(record)
        unknowns.extend(block_unknowns)
    return {"recommendations": recommendations, "unknown": unknowns}


def load_registry(path):
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    if isinstance(data, dict):
        entries = data.get("evidence", data.get("entries", []))
        ids = [e["id"] for e in entries
               if isinstance(e, dict) and "id" in e]
        return ids
    if isinstance(data, list):
        return [str(e) for e in data]
    raise ParseError("unrecognised registry shape in %s" % path)


def main(argv=None):
    parser = argparse.ArgumentParser(
        description="Rule-based extractor v0: controlled draft -> IR JSON.")
    parser.add_argument("draft", help="controlled Markdown draft file")
    parser.add_argument("--registry",
                        help="evidence registry JSON (evidence-registry.json)")
    parser.add_argument("--questions",
                        help="comma-separated frozen clinical-question IDs")
    args = parser.parse_args(argv)
    try:
        with open(args.draft, encoding="utf-8") as f:
            text = f.read()
    except OSError as e:
        print("error: cannot read draft: %s" % e, file=sys.stderr)
        return 1
    registry = None
    if args.registry:
        try:
            registry = load_registry(args.registry)
        except (OSError, ValueError, ParseError) as e:
            print("error: cannot load registry: %s" % e, file=sys.stderr)
            return 1
    questions = _split_list(args.questions) if args.questions else None
    try:
        result = parse_draft(text, registry=registry, questions=questions)
    except ParseError as e:
        print("error: %s" % e, file=sys.stderr)
        return 1
    json.dump(result, sys.stdout, indent=2, ensure_ascii=False)
    sys.stdout.write("\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
