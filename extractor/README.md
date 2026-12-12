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

## Next (Day 8–9)

- Lean JSON importer for the IR (consumes the v0 encoding in
  `INPUT_FORMAT.md`); round-trip check extractor output → Lean `Guideline`.
- Free-text handling beyond the controlled format stays out of scope for v0;
  unparseable text is `Unknown`, never a failure (SPEC.md §2).
