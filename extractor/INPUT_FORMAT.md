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

The Lean importer accepts two optional recommendation fields; extractor v0
does not emit either yet (both default when absent, so v0 output still
imports and round-trips against the frozen MVP data):

- `"topic"` (string): intervention-identity key. Absent / `""` = unkeyed
  (conservative: may conflict with anything). Two recommendations with
  distinct non-empty topics never conflict, however their populations
  overlap.
- `"appliesWhen"` (condition expression, same encoding as above): extra
  applicability condition beyond `population`, e.g. the assay type a
  recommendation is about. Absent / `null` = `{"tru": true}` (no extra
  condition).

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
