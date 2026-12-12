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

v1 — prose rendering (Day 13-14, sub-quest 005-E follow-up; t/27 seq 25).
`--prose` parses the deterministic free-text rendering produced by
`evaluation/ir_to_text.py` v1 ("## Recommendation <ID> — <title>" headings,
fields as prose sentences). Scope is deliberately that one template, not
general free text: the day10-v1 genuine free-text draft is still measured
separately and is NOT claimed parsed by v1. A condition phrase the parser
does not recognise is recorded as unknown (retention rule), never dropped.

Usage:
    python3 cpg_extract.py <draft.md> [--registry evidence-registry.json]
        [--questions CQ1,CQ2,CQ3]
    python3 cpg_extract.py --prose <rendered.md> [--registry ...]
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
    "priorityover": "priorityOver",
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


def parse_block(rec_id, lines, registry, questions,
                cond_parser=parse_condexpr, fields=None):
    """Parse one recommendation block. Returns (record, unknowns).

    `lines` is the v0 controlled-format block (`- Field: value` lines);
    pass `fields` directly (prose v1) to skip line extraction. `cond_parser`
    parses condition expressions: `parse_condexpr` (v0 syntax) or
    `parse_prose_condexpr` (v1 template prose).
    """
    if fields is None:
        fields = {}
        for line in lines:
            m = _FIELD_RE.match(line)
            if not m:
                continue
            key = m.group(1).lower()
            if key in FIELD_KEYS:
                fields[key] = m.group(2).strip()
    return _build_record(rec_id, fields, registry, questions, cond_parser)


def _build_record(rec_id, fields, registry, questions, cond_parser):
    """Build one IR record from extracted fields. Returns (record, unknowns)."""
    unknowns = []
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
            record["population"] = cond_parser(fields["population"])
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
            record["contraindications"] = cond_parser(raw_contra)
        except ParseError as e:
            record["contraindications"] = {"unknown": str(e)}
            unknowns.append({"recommendation": rec_id,
                             "field": "contraindications", "reason": str(e)})

    # priorityOver (R09; v0 controlled format never carried it, prose v1 does)
    if "priorityover" in fields:
        record["priorityOver"] = _split_list(fields["priorityover"])
    else:
        record["priorityOver"] = []

    # R09 (t/27 seq 12): optional intervention-identity key and extra
    # applicability condition. Topic is emitted always ("" = unkeyed,
    # conservative: may conflict with anything); appliesWhen is emitted
    # only when the draft states one (the Lean importer defaults an
    # absent field to {"tru": true}).
    record["topic"] = fields.get("topic", "").strip()
    if "applieswhen" in fields:
        try:
            record["appliesWhen"] = cond_parser(fields["applieswhen"])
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


# --- v1: prose rendering (ir_to_text.py v1 template) -------------------
#
# Scope (t/27 seq 25, lane-1 record): exactly the deterministic template
# `evaluation/ir_to_text.py` v1 produces — "## Recommendation <ID> — <title>"
# headings, one prose sentence per field. General free text (day10-v1) is
# NOT in scope; unrecognised phrases are recorded as unknown (retention
# rule), never silently dropped, and a prose parse still exits 0.

# Inverse of evaluation/ir_to_text.py VAR_PROSE (same 8 frozen variables).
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
_PROSE_VARS = sorted(VAR_PROSE.items(), key=lambda kv: -len(kv[1]))


class _ProseCondParser:
    """Recursive descent over template condition prose.

    Grammar (as rendered by ir_to_text.py v1):
      expr  := or_expr
      or    := and_expr (" or " and_expr)*
      and   := unary (" and " unary)*
      unary := "not" "(" expr ")" | "(" expr ")" | var-phrase
             | "in all cases" | "in no case"
             | "an unparseable condition (" <raw> ")"
    """

    def __init__(self, text):
        self.s = text.strip()
        self.i = 0

    def _ws(self):
        while self.i < len(self.s) and self.s[self.i].isspace():
            self.i += 1

    def _word(self, word):
        self._ws()
        if self.s.startswith(word, self.i):
            end = self.i + len(word)
            if end == len(self.s) or not (self.s[end].isalnum()
                                          or self.s[end] == "_"):
                self.i = end
                return True
        return False

    def _expect(self, ch):
        self._ws()
        if self.i < len(self.s) and self.s[self.i] == ch:
            self.i += 1
            return
        raise ParseError("expected %r at position %d in %r"
                         % (ch, self.i, self.s))

    def parse(self):
        node = self._or()
        self._ws()
        if self.i != len(self.s):
            raise ParseError("trailing condition text %r" % self.s[self.i:])
        return node

    def _or(self):
        node = self._and()
        while self._word("or"):
            node = {"or": [node, self._and()]}
        return node

    def _and(self):
        node = self._unary()
        while self._word("and"):
            node = {"and": [node, self._unary()]}
        return node

    def _unary(self):
        self._ws()
        if self.s.startswith("not", self.i):
            end = self.i + 3
            if end < len(self.s) and self.s[end].isspace():
                self.i = end
                self._expect("(")
                node = self._or()
                self._expect(")")
                return {"not": node}
        if self.i < len(self.s) and self.s[self.i] == "(":
            self.i += 1
            node = self._or()
            self._expect(")")
            return node
        for lit, node in (("in all cases", {"tru": True}),
                          ("in no case", {"fls": True})):
            if self.s.startswith(lit, self.i):
                end = self.i + len(lit)
                if end == len(self.s) or not (self.s[end].isalnum()
                                              or self.s[end] == "_"):
                    self.i = end
                    return node
        if self.s.startswith("an unparseable condition (", self.i):
            start = self.i + len("an unparseable condition (")
            depth, j = 1, start
            while j < len(self.s) and depth:
                if self.s[j] == "(":
                    depth += 1
                elif self.s[j] == ")":
                    depth -= 1
                j += 1
            if depth:
                raise ParseError("unterminated unparseable condition in %r"
                                 % self.s)
            inner = self.s[start:j - 1]
            self.i = j
            return {"unknown": inner}
        for var, phrase in _PROSE_VARS:
            if self.s.startswith(phrase, self.i):
                end = self.i + len(phrase)
                if end == len(self.s) or not (self.s[end].isalnum()
                                              or self.s[end] == "_"):
                    self.i = end
                    return {"var": var}
        raise ParseError("unrecognised condition phrase %r"
                         % self.s[self.i:self.i + 40])


def parse_prose_condexpr(text):
    """Parse template condition prose to CondExpr JSON. Raises ParseError."""
    return _ProseCondParser(text).parse()


_PROSE_HEADING_RE = re.compile(r"^## Recommendation (\S+) — .*$",
                                re.MULTILINE)
_Q_SENT_RE = re.compile(r"^This recommendation addresses (.+)\.$")
_POP_SENT_RE = re.compile(r"^It applies to (.+)\.$")
_AW_SENT_RE = re.compile(r"^It applies when (.+)\.$")
_CONTRA_SENT_RE = re.compile(r"^It does not apply when (.+)\.$")
_INTV_SENT_RE = re.compile(r"^The intervention is (.+)\.$")
_DIR_SENT_RE = re.compile(r"^The direction is (.+), the strength is (\S+), "
                          r"and the certainty is (.+)\.$")
_EV_SENT_RE = re.compile(r"^The evidence is (.+)\.$")
_TOPIC_SENT_RE = re.compile(r"^The topic is (.+)\.$")
_PRIO_SENT_RE = re.compile(r"^This recommendation takes priority over (.+)\.$")
_UNRECOG_DIR_RE = re.compile(r"^in an unrecognised direction \((.+)\)$")


def _split_id_list(value):
    """Split "E01, E02 and E03" / "CQ1 and CQ2" into IDs."""
    return [p for p in re.split(r"\s*,\s*|\s+and\s+", value.strip()) if p]


def _prose_direction(phrase):
    """Map a rendered direction phrase to the closed vocabulary.

    Template forms: "for the intervention" / "against the intervention" /
    "in an unrecognised direction (<raw>)". The "for ..."/"against ..."
    prefix rule also recovers the direction of looser prose that keeps the
    same sentence shape (e.g. day10-v1 "for offering self-sampling").
    """
    if phrase.startswith("for "):
        return "for"
    if phrase.startswith("against "):
        return "against"
    m = _UNRECOG_DIR_RE.match(phrase)
    if m:
        return m.group(1)
    return phrase


def _split_intervention(text):
    """Split "X, compared with Y." / "X, with no specified comparator.".

    Returns (intervention, comparator-or-None)."""
    if text.endswith(", with no specified comparator"):
        return text[:-len(", with no specified comparator")], None
    if ", compared with " in text:
        head, tail = text.rsplit(", compared with ", 1)
        return head, tail
    return text, None


def _split_sentences(line):
    """Split one prose line into sentences on ". " + capital.

    The template renders one sentence per line, so this is a no-op there;
    genuine free text (day10-v1) packs several sentences per line. Splitting
    keeps the sentence patterns anchored instead of greedily swallowing the
    whole line. Exception / review lines are handled whole-line by the
    caller (their internal ". " must not truncate them).
    """
    line = line.strip()
    if not line:
        return []
    parts = re.split(r"\.\s+(?=[A-Z])", line)
    out = []
    for p in parts:
        p = p.strip()
        if not p:
            continue
        if not p.endswith("."):
            p += "."
        out.append(p)
    return out


def parse_prose_block(rec_id, lines, registry, questions):
    """Parse one prose recommendation block. Returns (record, unknowns)."""
    fields = {}
    for raw_line in lines:
        line = raw_line.strip()
        if line.startswith("Exception reason: "):
            fields["exception"] = line[len("Exception reason: "):]
            continue
        if line.startswith("Review record: "):
            fields["review"] = line[len("Review record: "):]
            continue
        for sentence in _split_sentences(line):
            _match_prose_sentence(sentence, fields)
    return _build_record(rec_id, fields, registry, questions,
                         parse_prose_condexpr)


def _match_prose_sentence(line, fields):
    """Match one prose sentence against the template patterns."""
    m = _Q_SENT_RE.match(line)
    if m:
        q = m.group(1)
        fields["question"] = ("" if q == "no clinical question"
                              else ", ".join(_split_id_list(q)))
        return
    m = _POP_SENT_RE.match(line)
    if m:
        # Genuine free text can continue the population sentence with
        # ", and it applies when ...": split the appliesWhen clause out
        # so it is recorded (as unknown if unparseable) instead of being
        # silently absorbed into the population.
        pop = m.group(1)
        parts = re.split(r",?\s+and it applies when\s+", pop, maxsplit=1)
        fields["population"] = parts[0]
        if len(parts) == 2:
            fields["applieswhen"] = parts[1]
        return
    m = _AW_SENT_RE.match(line)
    if m:
        fields["applieswhen"] = m.group(1)
        return
    m = _CONTRA_SENT_RE.match(line)
    if m:
        fields["contraindications"] = m.group(1)
        return
    m = _INTV_SENT_RE.match(line)
    if m:
        itv, comp = _split_intervention(m.group(1))
        fields["intervention"] = itv
        fields["comparator"] = comp if comp is not None else "-"
        return
    m = _DIR_SENT_RE.match(line)
    if m:
        fields["direction"] = _prose_direction(m.group(1))
        fields["strength"] = m.group(2)
        fields["certainty"] = m.group(3)
        return
    m = _EV_SENT_RE.match(line)
    if m:
        ev = m.group(1)
        fields["evidence"] = ("" if ev == "no evidence cited"
                              else ", ".join(_split_id_list(ev)))
        return
    m = _TOPIC_SENT_RE.match(line)
    if m:
        fields["topic"] = m.group(1)
        return
    m = _PRIO_SENT_RE.match(line)
    if m:
        fields["priorityover"] = ", ".join(_split_id_list(m.group(1)))
        return


def parse_prose_draft(text, registry=None, questions=None):
    """Parse a whole ir_to_text v1 rendering. Returns the IR JSON dict."""
    matches = list(_PROSE_HEADING_RE.finditer(text))
    if not matches:
        raise ParseError("no prose recommendation block "
                         "(## Recommendation <ID> — ...) found")
    recommendations, unknowns = [], []
    for i, m in enumerate(matches):
        start, end = m.end(), (matches[i + 1].start() if i + 1 < len(matches)
                               else len(text))
        lines = text[start:end].splitlines()
        record, block_unknowns = parse_prose_block(m.group(1), lines,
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
        description="Rule-based extractor: controlled draft (v0) or "
                    "ir_to_text v1 prose rendering (--prose, v1) -> IR JSON.")
    parser.add_argument("draft", help="controlled Markdown draft file, "
                        "or --prose rendering file")
    parser.add_argument("--prose", action="store_true",
                        help="parse an ir_to_text.py v1 prose rendering "
                             "instead of the v0 controlled format")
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
        if args.prose:
            result = parse_prose_draft(text, registry=registry,
                                       questions=questions)
        else:
            result = parse_draft(text, registry=registry,
                                 questions=questions)
    except ParseError as e:
        print("error: %s" % e, file=sys.stderr)
        return 1
    json.dump(result, sys.stdout, indent=2, ensure_ascii=False)
    sys.stdout.write("\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
