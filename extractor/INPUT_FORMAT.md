# Extractor input format (controlled text, v0) — Quest 005, Day 8–9 (005-E)

Rule-based baseline extractor. Input is a controlled Markdown draft, not
free text: each recommendation is one `## <ID>` block with fixed `- Key:
value` fields. Free-text guideline drafts are out of scope for v0; the
extractor is the Mode A arm (SPEC.md §6) and its output feeds the Lean
verifier via the IR JSON mapping in `lean/GuidelineCompiler/GuidelineIR.lean`.

## Block format

```markdown
## R-HPV-01
- Question: CQ1
- Population: age30_60
- Topic: offer-self-sampling
- Intervention: Offer HPV self-sampling as an additional approach
- Comparator: Clinician-collected sampling
- Direction: for
- Strength: strong
- Certainty: moderate
- Evidence: E01
- Exception: -
- Review: -
- Contraindications: none
```

## Fields

| Field | Required | Values |
|---|---|---|
| `Question` | yes | comma-separated frozen clinical-question IDs (`CQ1`–`CQ3`) |
| `Population` | yes | condition expression (see below) over the 8 frozen variables |
| `Intervention` | yes | free text (kept verbatim; the extractor does not judge it) |
| `Comparator` | no | free text, or `-` / `none` = no comparator (recorded as `null`, R04) |
| `Direction` | yes | `for` / `against` |
| `Strength` | yes | `strong` / `conditional` |
| `Certainty` | yes | `high` / `moderate` / `low` / `veryLow` (also `very-low`, `very low`) / `unknown` |
| `Evidence` | yes | comma-separated registry IDs (`E01`–`E06`) |
| `Exception` | no | free text, or `-` = none (R07 checks presence only) |
| `Review` | no | free text, or `-` = none |
| `Contraindications` | no | condition expression, or `none` = `fls` |
| `Topic` | no | intervention-identity key (R09, t/27 seq 12); absent = `""` (unkeyed, conservative) |
| `AppliesWhen` | no | condition expression (same syntax as `Population`); absent = no extra condition (Lean default `tru`) |

## Condition expressions

`AND` / `OR` / `NOT` (case-insensitive), parentheses, and the 8 frozen
variable names from `examples/mvp-hpv/scope.md`:

`age30_60`, `pregnant`, `livingWithHIV`, `overdue`, `selfSampleOffered`,
`pcrAssay`, `signalAssay`, `positiveSelfSample`.

Examples: `age30_60`, `age30_60 AND overdue`, `positiveSelfSample`,
`age30_60 AND NOT pregnant`. JSON encoding (v0, pinned here until the Lean
JSON importer lands): `{"var": "age30_60"}`, `{"tru": true}`,
`{"fls": true}`, `{"not": <expr>}`, `{"and": [<expr>, <expr>]}`,
`{"or": [<expr>, <expr>]}`.

## Optional R09 fields in the JSON output (t/27 seq 12)

The Lean importer accepts two optional recommendation fields; the
extractor emits them when the draft carries `Topic:` / `AppliesWhen:`
lines (the frozen draft does, for all 5 recommendations):

- `"topic"` (string): intervention-identity key. Absent / `""` = unkeyed
  (conservative: may conflict with anything). Two recommendations with
  distinct non-empty topics never conflict, however their populations
  overlap. The extractor emits `"topic"` always (default `""`).
- `"appliesWhen"` (condition expression, same encoding as above): extra
  applicability condition beyond `population`, e.g. the assay type a
  recommendation is about. Absent / `null` = `{"tru": true}` (no extra
  condition). The extractor emits it only when the draft states one; an
  unparseable value becomes `{"unknown": ...}` and is recorded in the
  top-level `unknown` list (retention rule), never silently dropped.

- `"topic"` (string): intervention-identity key. Absent / `""` = unkeyed
  (conservative: may conflict with anything). Two recommendations with
  distinct non-empty topics never conflict, however their populations
  overlap.
- `"appliesWhen"` (condition expression, same encoding as above): extra
  applicability condition beyond `population`, e.g. the assay type a
  recommendation is about. Absent / `null` = `{"tru": true}` (no extra
  condition).

## Prose rendering input format (v1, `--prose`)

`--prose` parses the deterministic free-text rendering produced by
`evaluation/ir_to_text.py` v1 — not general free text. Each recommendation
is one `## Recommendation <ID> — <title>` block with one prose sentence
per field:

```markdown
## Recommendation R-HPV-02 — PCR-based hrHPV DNA test on a self-collected sample

This recommendation addresses CQ2.
It applies to women aged 30-60.
It applies when (a PCR-based assay is used) and (not (a signal-amplification assay is used)).
The intervention is PCR-based hrHPV DNA test on a self-collected sample, compared with Same assay on a clinician-collected sample.
The direction is for the intervention, the strength is conditional, and the certainty is moderate.
The evidence is E03 and E04.
The topic is pcr-assay-accuracy.
```

Condition prose uses the 8 frozen variable phrases (`women aged 30-60`,
`pregnant`, `living with HIV`, `overdue for screening`, `offered a
self-sample`, `a PCR-based assay is used`, `a signal-amplification assay
is used`, `a positive HPV self-sample`), `and` / `or` / `not (...)`,
parentheses, `in all cases` (`tru`), `in no case` (`fls`), and
`an unparseable condition (<raw>)` (→ `{"unknown": <raw>}`). A phrase the
parser does not recognise is recorded as unknown, never dropped.
Multi-sentence lines are split before matching, so a line carrying several
sentences does not swallow fields; `Exception reason:` / `Review record:`
lines are taken whole-line. The direction phrase maps by `for ...` /
`against ...` prefix, or `in an unrecognised direction (<raw>)` → raw.

## Unknown handling (retention rule, SPEC.md §2)

Nothing is silently dropped. A value the extractor cannot parse is emitted
as `unknown` (certainty) or recorded in the top-level `unknown` list with
the recommendation ID and the field name, and the run still exits 0 —
`Unknown` is not a failure. Structural failure (unreadable file, no
recommendation block found) exits 1.

## Reproducibility (AGENTS.md)

Python 3 standard library only — no third-party dependencies, no model
weights, no randomness, single-threaded. Pin: Python 3.12. Output field
order is fixed; the same input always produces byte-identical output.
