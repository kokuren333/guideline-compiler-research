# extractor

Classical-NLP extractor. Rule-based first, BERT later (pinned weights, CPU only). See SPEC.md §4.

## v0 — rule-based baseline (Day 8–9, sub-quest 005-E)

- `cpg_extract.py` — stdlib-only deterministic extractor: controlled Markdown
  draft → Guideline IR JSON. No third-party dependencies, no randomness,
  single-threaded; same input → byte-identical output (Python 3.12).
- `INPUT_FORMAT.md` — the controlled input format (pinned v0) and the
  CondExpr JSON encoding.
- `test_cpg_extract.py` — 17 tests (stdlib `unittest`):
  `python3 -m unittest discover -s extractor -v` from the repo root.
  The frozen-draft tests pin the extractor output against the frozen MVP
  data (IDs, questions, direction, strength, certainty, evidence IDs,
  population expressions, R09 topics / appliesWhen); the unknown-handling
  tests pin the retention rule (unparseable → `unknown` / recorded, never
  silently dropped).
- Input: `examples/mvp-hpv/draft-controlled.md` — controlled-text rendering
  of the 5 frozen MVP skeletons. The frozen sources
  (`clinical-questions.md` / `scope.md` / `evidence-registry.json`) are
  untouched; if the rendering disagrees with them, the frozen sources win.

## v1 — prose rendering (Day 13–14, t/27 seq 25)

- `cpg_extract.py --prose` — parses the deterministic prose rendering
  produced by `evaluation/ir_to_text.py` v1 (`## Recommendation <ID> —`
  headings, one prose sentence per field, condition prose back to CondExpr
  JSON). Sentence splitting handles multi-sentence lines; a `for ...` /
  `against ...` direction-prefix rule recovers the direction of looser
  prose that keeps the same sentence shape. Scope is exactly that one
  template, not general free text (SPEC §10, lane-1 record).
- `test_cpg_extract.py` — 25 tests (stdlib `unittest`):
  `python3 -m unittest discover -s extractor -v` from the repo root.
  The prose round-trip test renders all 17 benchmark cases and requires
  field-for-field equality with the source IR (except the two import-error
  cases, where the unparseable field is recorded as unknown); the day10
  test pins the partial recovery on genuine free text (5/5 recs, question
  / direction / strength / certainty / evidence / topic correct,
  populations + appliesWhen conditions unknown and recorded).
- Runner: `evaluation/run_arm_c.py` — S1 with v1: 17/17 verdicts match,
  detection 8/8, field F1 0.999; day10-v1: F1 0.764.

## Next (Day 8–9)

- Lean JSON importer for the IR (consumes the v0 encoding in
  `INPUT_FORMAT.md`); round-trip check extractor output → Lean `Guideline`.
- Free-text handling beyond the controlled format stays out of scope for v0;
  unparseable text is `Unknown`, never a failure (SPEC.md §2).
