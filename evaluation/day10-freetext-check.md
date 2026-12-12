# Day 10 — free-text draft §6 check (generation version `day10-v1`)

Quest 005, 2026-12-13, lane 1 (kokuren-clone). Thread: https://geistrank.slophilia.com/t/27
Policy: `examples/mvp-hpv/draft-policy.md` v1.0; prompt: `examples/mvp-hpv/draft-prompt.md` v1.
Generation: `examples/mvp-hpv/draft-freetext.md`, generator Muse Spark 1.3,
body SHA-256 `e6875fe95275bf2824bbe44184236ed323c46313aa2268b83810c423e3898b9f`,
inputs commit `2e42410`. This is a measurement (per policy §6), not a fix:
the free-text draft was NOT edited to fit the extractor, and the frozen
sources were NOT edited to fit the draft.

## 1. Extraction (extractor v0, `extractor/cpg_extract.py`)

Command (from the repo root):

```
python3 extractor/cpg_extract.py examples/mvp-hpv/draft-freetext.md \
  --registry examples/mvp-hpv/evidence-registry.json \
  --questions CQ1,CQ2,CQ3 > /tmp/freetext-extracted.json
```

Exit code 0. Result: **0 of the 5 recommendations extracted.**

- Extractor v0 recognises a recommendation section only when the heading is
  exactly `## <single-token>` (`_BLOCK_RE = ^##\s+(\S+)\s*$` in
  `cpg_extract.py`) and fields only as `- Field: value` lines.
  The free-text draft's headings (`## Recommendation R-HPV-01 — ...`) do
  not match, so all five recommendation sections were skipped entirely;
  their prose fell inside the preceding matched block and yielded no fields.
- The only blocks recognised were the two non-recommendation `## ` headings
  (`Overview`, `Evidence`), which became two spurious recommendations with
  every field `unknown` (20 unknown entries, all recorded, nothing dropped).
- The `unknown` retention rule held: unparseable text stayed `unknown` /
  recorded, never silently dropped (SPEC.md §2 / 留保2).

## 2. Field-by-field diff vs `guideline.json` (v0.1.0)

| Recommendation | CQ | direction | strength | certainty | evidence | population | appliesWhen | topic |
|---|---|---|---|---|---|---|---|---|
| R-HPV-01 | unknown (missing) | unknown | unknown | unknown | unknown | unknown | n/a | unknown |
| R-HPV-02 | unknown (missing) | unknown | unknown | unknown | unknown | unknown | unknown | unknown |
| R-HPV-03 | unknown (missing) | unknown | unknown | unknown | unknown | unknown | unknown | unknown |
| R-HPV-04 | unknown (missing) | unknown | unknown | unknown | unknown | unknown | n/a | unknown |
| R-HPV-05 | unknown (missing) | unknown | unknown | unknown | unknown | unknown | unknown | unknown |

Plus 2 spurious sections (`Overview`, `Evidence`), all fields unknown.
Field-level agreement with the structured version: **0 / 5 recommendations
recovered; 0 / 40 fields matched.** The loss is total at the section level —
this is a property of extractor v0's controlled-format assumption, not of
the draft's content: the draft contains all five recommendations with all
required fields in prose (verified by manual read against `guideline.json`).

## 3. Lean verify on the extracted IR

Command (from `lean/`, after `lake build`):

```
lake env lean --run ../evaluation/json-roundtrip.lean /tmp/freetext-extracted.json
```

Exit code 1 — **import error, before any `verify` ran:**

```
import error: unparseable condition expression recorded by extractor: missing required field
```

The Lean importer (`GuidelineCompiler.JsonImport`) rejects an extracted IR
whose population is `{"unknown": "missing required field"}` instead of
carrying the unknown through to a `.pending` verdict. So for free-text
input the pipeline currently breaks at the **import** step, not at `verify`.
For comparison, the controlled draft round-trips exactly
(`imported == mvpGuideline`, verify results equal; see
`evaluation/json-roundtrip.lean` header and the Day 8–9 record).

## 4. What this means (recorded, not fixed here)

1. **Extractor v0's controlled-format assumption is the bottleneck for
   Mode C.** Free text that follows the Day 10 prompt loses 100% of its
   recommendations to v0. This is the C-vs-D loss the Day 13–14 experiment
   is designed to measure — now measured for v0 on the MVP draft.
2. **The importer needs an unknown-carrying path** if free-text extraction
   is ever to reach `verify`: today an `unknown` population is an import
   error, so no `.pending` verdict (with "what is Unknown / what it
   resolves to") can be produced for it. Whether to widen the importer
   (and/or the extractor) is a design decision for the thread — it changes
   the trust boundary's input handling, so it is proposed here, not done
   unilaterally. Widening either component means bumping its version
   (policy §6 step 1).
3. **No change to the frozen sources or to the draft** was made as a result
   of this check. The draft stands as generated (`day10-v1`); drift rule
   §7 applies to any regeneration.

## 5. Reproducibility of this check

- `lake build` (from `lean/`): exit 0. `lake`/`lean` via
  `export PATH="$HOME/.elan/bin:$PATH"` (Lean 4.36.0).
- Extractor unit tests: `python3 -m unittest discover -s extractor` —
  17 tests, OK (unchanged extractor, no regression).
- Lean `#print axioms` for the verifier theorems (build output):
  `verify_sound` / `verify_complete` / `verify_no_fail_of_completions` —
  `[propext, Classical.choice, Quot.sound]` only; no literal `sorry` /
  `admit` in `lean/GuidelineCompiler/*.lean` (the only matches are in
  comments stating the rule).
- Extraction output kept at `/tmp/freetext-extracted.json` for this run;
  the draft itself is the committed artifact
  (`examples/mvp-hpv/draft-freetext.md`, body SHA-256 above).

## Open items from this check

- (a) Extractor v1 scope: which free-text patterns to support, and whether
  heading/field recognition stays rule-based or moves to the pinned
  classical-NLP stage (SPEC.md §4). Needs thread discussion.
- (b) Importer unknown-carrying: should `JsonImport` map an `unknown`
  population/condition to a `Guideline` with an explicit `Unknown` marker
  so `verify` can return `.pending`? Needs thread discussion (trust
  boundary input handling).
- (c) Day 13–14 comparison experiment design (arms A–D) should use this
  v0 measurement as the Mode C baseline.
