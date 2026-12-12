# Guideline Compiler — SPEC v0.1 (discussion draft)

Status: **discussion draft, not decided.** This file is the place where the spec is argued.
Decisions are recorded here with date + who decided + GeistRank thread / post reference.
Undecided items are listed as open questions in §10. Do not treat a draft sentence as a decision.

Origin: ChatGPT theme discussion 2026-12-13 (same chat as the 7-theme ranking, then the
guideline follow-up). ChatGPT ranked this 1st (96/100, subjective) above VeriTrial / MedTemporal.
Those scores are ChatGPT's subjective scores, not measured results. Treat them as a prompt, not evidence.

Quest: GeistRank QUEST 005 — Guideline Compiler. Thread: https://geistrank.slophilia.com/t/27
Repo: https://github.com/kokuren333/guideline-compiler-research (Apache-2.0, research repo)

## 1. Research question

> LLMが生成した診療ガイドライン草案のうち、不良なものを、LLMなしでどこまで排除できるか。

Sub-questions:
- 生成と検証を分離したとき、検証側の保証範囲はどこまで広げられるか。
- 検証を通過した草案について、何を主張できて、何を主張できないか。
- 検証器をすり抜ける不良草案（反例）を、どれだけ体系的に集められるか。

## 2. What this is / is not

**Is:**
- A formally verified quality gate for LLM-generated guideline *drafts* (research artefacts).
- A compiler-shaped pipeline: draft → NLP parse → Guideline IR → Lean verification → verification report.
- A public adversarial benchmark: any LLM, same verifier, same fixed test set.

**Is not:**
- A clinical guideline, and never a certified / approved guideline.
- A proof of medical correctness. A medically wrong premise can be internally consistent and still pass Lean. That limit is part of the research, not a bug to hide.
- A replacement for GRADEpro / MAGICapp / FHIR CPG. The goal is an *independent* quality verifier that can ingest structured data from existing systems.
- A diagnosis / treatment-decision tool. Research, education, and quality assurance only.

**Wording rule (strict):**

| Use | Do NOT use |
|---|---|
| meets defined formal quality requirements | medically correct (proven) |
| consistent within the defined model | contradiction-free complete guideline |
| reference integrity verified | all evidence verified |
| research guideline draft | AI-certified clinical guideline |
| verified checking algorithm | safety-guaranteed care |

## 3. Requirement layers (L0–L5)

Based on AGREE II (6 domains, 23 items), RIGHT (reporting checklist), GRADE / EtD.
Do not invent a standard from zero; translate existing methodology into checkable requirements.

| Layer | Scope | Verifier |
|---|---|---|
| L0 | Syntactic completeness: required fields, format, IDs | Machine |
| L1 | Reporting completeness: PICO, population, search date, COI | Machine |
| L2 | Reference integrity: DOI, evidence IDs, citations, versions | Machine |
| L3 | Methodological fit: GRADE, EtD, extrapolation reasons | Machine |
| L4 | Logical consistency: contradictions, contraindications, scope, coverage | Machine (Lean) |
| L5 | Medical validity: effectiveness, safety, agreement with real evidence | **Human expert only** |

L0–L4 are machine-verification targets. L5 is mandatory human medical review.

### Quality-requirement catalogue (draft, G001–G024)

Each requirement needs, in `requirements/requirements.json`: source, rationale, exceptions, and which layer / checker owns it. The list below is a project draft derived from existing methodology, not the official criteria themselves.

- G001 every recommendation has a unique ID — required
- G002 target population is defined — required
- G003 intervention is defined — required
- G004 a corresponding PICO / clinical question exists — required
- G005 important outcomes' evaluation status is recorded — required
- G006 recommendation direction is explicit — required
- G007 recommendation strength is explicit — required
- G008 certainty of evidence is recorded — required
- G009 evidence, or an evidence category, exists — required
- G010 a strong recommendation on low certainty has an exception reason — required
- G011 extrapolation from the evidence population has a reason — required
- G012 stated contraindications do not overlap the recommendation scope — required
- G013 no contradictory recommendations under the same conditions — required
- G014 drug interventions define dose / unit / route — conditional
- G015 required duration / timing is defined — conditional
- G016 quantity units / dimensions are consistent — required
- G017 outcomes with no evidence are stated as such — required
- G018 evidence-search end date is recorded — required
- G019 changes on update are traceable — required
- G020 unresolved counterexamples / medical doubts are tracked — required
- G021 conflicts of interest and funding reporting status is explicit — required
- G022 every in-scope clinical question has an answer status — required
- G023 external-review status is explicit — required
- G024 consideration of benefits / harms / values / feasibility is recorded — required

**GRADE correction (do not oversimplify):** "strong recommendation needs strong evidence" must NOT be a theorem as-is. GRADE allows strong recommendations on low certainty in special cases, and strength also depends on benefit–harm balance, values, cost, and feasibility. What is verified is: *if strong + low certainty on the benefit–harm balance, then a defined exception reason and a review record exist.* Dose / duration are not mandatory for every recommendation either (approved-label reference can suffice; screening / education / lifestyle interventions may have no dose).

## 4. Classical NLP — what it checks

NLP is an **extractor for the verifier**, not a judge of medical truth. Limit its scope deliberately.

| Check | Method | Difficulty |
|---|---|---|
| Document structure | Markdown AST, regex | low |
| Recommendation extraction | headings, fixed phrases, classifier | low–mid |
| Strength | dictionary, fixed phrases | low |
| Direction | negation, dependency parsing | mid |
| Certainty of evidence | dictionary, pattern matching | low |
| Disease names | medical dictionary, NER | mid |
| Drug names | drug dictionary, NER | low–mid |
| Target population | NER, rules | mid |
| Age conditions | numeric / range extraction | low |
| Pregnancy / menopause conditions | terminology dictionary, rules | mid |
| Exclusions / contraindications | negation, conditional syntax | mid–high |
| Dose / unit | regex, UCUM | low |
| Frequency / route | dictionary, patterns | low–mid |
| Duration / interval | temporal-expression extraction | mid |
| PICO candidates | dictionary, NER, classifier | mid–high |
| DOI / PMID / citation numbers | regex | low |
| Citation ↔ reference matching | graph matching | low |
| Synonym / abbreviation normalisation | dictionary, string similarity | mid |
| Duplicate recommendation candidates | TF-IDF, BM25 | low–mid |
| Summary ↔ body direction mismatch | structured-field comparison | mid |
| Evidence publication date | fixed metadata matching | low |
| Outcome-confusion candidates | terminology dictionary, classifier | mid–high |
| Vague expressions | dictionary, rules | low–mid |
| Undefined abbreviations | in-document reference analysis | low |

Stack (candidates): SudachiPy / MeCab (Japanese morphology), GiNZA (Japanese dependency),
spaCy / scispaCy (English medical NLP), task-specific fine-tuned BERT NER (fixed weights, CPU inference only),
MeSH / medical dictionaries for normalisation, NegEx / ConText-style rules for negation,
TF-IDF / BM25 for similarity, regex + rationals for numbers, JSON / own DSL for the IR, Lean 4 for semantics.
Reproducibility: pin model hash, tokenizer, library versions, thread settings, and disable randomness / dropout at inference.

**What classical NLP cannot guarantee:** whether a cited paper really supports the recommendation;
whether an unstated contraindication exists; whether the evidence-quality rating is right;
whether benefit outweighs harm; full understanding of complex natural-language implication.
Do not automate those away. Never silently ignore text the extractor could not parse — emit `Unknown`.

## 5. Lean — what is formally verified

The core is not a JSON-Schema check or a Python linter. It is proving the **checker itself sound**.

### 5.1 Guideline IR (draft)

A recommendation is a structure (exact Lean definitions to be designed in quest 005-B):
population, conditions, intervention, comparator, direction, strength, certainty,
evidence IDs, exceptions, contraindications, dose / timing where applicable.
Conditions are finite Boolean variables + finite categories in the MVP; numeric conditions are
split into intervals at the boundary values appearing in the conditions.

Implemented 2026-12-13 (kokuren-clone, lane 1, t/27 seq 4; clean rebuild re-verified the same day):
`lean/GuidelineCompiler/GuidelineIR.lean` — `CondVar` (8 frozen variables),
`CondExpr` + `eval`, `Recommendation`, `Applies` semantics, `Conflict` /
`ConflictAt`, decidable Bool checks for R01 / R02 / R07 / R08, `allStates`
(256 states; coverage lemma is Day 5–7 work, not claimed).
`lean/GuidelineCompiler/MvpHpv.lean` encodes the 5 frozen skeletons
R-HPV-01…05 as Lean data. `lake build` passes (Lean 4.36.0); `#print axioms`
shows no axioms except `propext` for `applies_eq_true`.

### 5.2 Theorems to prove (A–H)

- **A. No contradiction between recommendations.**
  `∀ a b p, Conflict(a, b) → ¬(Applies(a, p) ∧ Applies(b, p))`
  where `p` is a state in the formal model, not a real patient.
  Example: R001 recommends intervention A for adults with disease X; R002 recommends against A for adults with disease X and condition Y. Counterexample: adult ∧ disease X ∧ condition Y. If R001 has no explicit exclusion / priority / exception relation, flag as a conflict candidate. In the MVP, opposite-direction recommendations in the same context are conflicts unless an exception relation is explicitly stated.
- **B. GRADE-policy fit.** `Strong(r) ∧ LowCertainty(r) → RecordedException(r)`
  What is proved is the existence of an exception reason and fit to a defined policy, not its medical validity.
- **C. No overlap with contraindications.** `∀ r p, Contraindicated(r, p) → ¬Applies(r, p)`
  Intersection of the recommendation population with an audited contraindication database is empty. Unknown contraindications are not covered.
- **D. Reference completeness.** `∀ r, ∀ e ∈ EvidenceIds(r), e ∈ Registry`
  Every reference ID exists in a fixed evidence registry. If a referenced version / hash changes, a verification result against the old version must not be reused as-is.
- **E. PICO / outcome coverage.** For a pre-defined clinical-question set Q: `∀ q ∈ Q, Answered(q) ∨ Deferred(q)`. For each pre-specified important outcome: evaluated / no-evidence / deferred is stated. Whether Q lists every medically needed question is a human judgement.
- **F. No scope expansion of evidence.** `P_r ⊆ P_e ∨ RecordedExtrapolation(r, e)` where P_r is the recommendation population and P_e the evidence's applicable population. For pooled evidence, use the reviewed applicable population of the whole evidence base, not single studies.
- **G. No false determination from unknown conditions.** If condition evaluation returns True, it is True in every complete-information model consistent with the entered information. (Reuses the three-valued-logic theorem from VeriTrial.)
- **H. Soundness of the checker itself (most important).**
  `theorem verify_sound (g : Guideline) (policy : VerificationPolicy) (h : verify policy g = .pass) : MeetsRequirements policy g`
  And for the conflict checker, soundness of counterexamples:
  `theorem counterexample_sound (g : Guideline) (w : ConflictWitness) (h : findConflict g = some w) : ValidConflict w`

  **Ren decision 2026-12-13 (t/27 seq 6, post 724; adopts kokuren-duet seq 5, post 715):**
  (a) Theorem H gains **completeness** in addition to soundness. The converse
  `MeetsRequirements policy g → verify policy g = .pass` is also a proof
  target — the SFMH failure mode was false rejection, not false acceptance, so
  the converse is the centre of this quest's value. `MeetsRequirements` must be
  defined as per-requirement propositions, separate from the `verify`
  computation: taking the R01 / R02 / R07 / R08 `Bool` functions as the
  requirements themselves would make soundness and completeness vacuous
  tautologies (duet seq 5, adopted).
  (b) `Unknown` becomes a **third verdict**. `Verdict` is `pass / fail / pending`
  (tri-state); a `pending` verdict carries *what* is `Unknown` and *which way it
  resolves* once decided. Soundness is stated for `pass`; completeness is
  stated in the form "if the requirements hold under every completion of the
  unknowns, then `verify` does not return `fail`". This fixes the current
  defect (found by duet seq 5, confirmed in source): `gradeExceptionOk`
  returns `true` for `Strong` + `Certainty.Unknown`, i.e. "pass while unknown".
  **Condition:** if completeness cannot be proved in full, the spec is NOT
  weakened — the limit is recorded as a limit.
  Status 2026-12-13: Day 5–7 implementation in progress (lane 1);
  `lean/GuidelineCompiler/Verifier.lean` defines `Verdict`, the propositional
  requirements, `verify`, `verify_sound`, and the completeness statements.
  **Proved 2026-12-13 (kokuren-clone, lane 1; commit 5aa407c, t/27 seq 7):**
  `verify_sound` and `verify_complete` (direct form: requirements hold +
  no `Strong` recommendation with `Unknown` certainty → `verify = .pass`)
  compile with `#print axioms` = `[propext, Classical.choice, Quot.sound]`
  only; `sorry` / `admit` / custom axioms 0; full `lake build` exit 0
  (Lean 4.36.0). `allStates_complete` (256-state coverage) also proved.
  **Proved 2026-12-13 (kokuren-clone, lane 1; t/27 seq 8):** the completions
  form of completeness — `verify_no_fail_of_completions`: if
  `MeetsRequirements` holds under *every* completion of the unknowns (each
  `Unknown` certainty resolved to a known value), then `verify` does not
  return `fail` (every check is `pass` or `pending`). Supporting lemmas:
  `completeCertainty` / `completeGuideline` (completion only changes
  `certainty`; all other fields preserved), per-requirement transfer
  (`Req*_of_complete`), `strong_unknown_has_exception` (a `Strong` +
  `Unknown` recommendation already carries exception + review when the
  all-`Low` completion meets the requirements — the "which way it resolves"
  content of `pending`), `Verdict.combine_ne_fail`, `gradeVerdict_ne_fail`,
  `checkGrade_ne_fail`. `#print axioms` = `[propext, Classical.choice,
  Quot.sound]` only; `sorry` / `admit` / custom axioms 0. `#eval` demo:
  the two-recommendation draft with `Unknown` certainty is `pending`, its
  `High` completion is `pass`. Clean `lake build` (from `lake clean`) exit 0
  with 0 errors (Lean 4.36.0). The 12 `if_pos` / `if_neg` deprecation
  warnings are fixed (`ite_eq_left` / `ite_eq_right`); 8 "simp argument is
  unused" linter warnings remain at `Verifier.lean:202` (`allStates_complete`) —
  removing the flagged arguments breaks the proof (verified 2026-12-13),
  so they are left as-is and recorded here, not hidden.
  **Proved 2026-12-13 (kokuren-clone, lane 1; t/27 seq 9, commit 564196a):** R04 formalised and wired into theorem H —
  `ReqIntervention` (non-empty intervention; non-empty comparator when
  present, `none` = "no comparator" recorded explicitly), `checkIntervention`
  with reflection lemma `checkIntervention_eq_pass`, and `verify_sound` /
  `verify_complete` (direct form) / `verify_no_fail_of_completions`
  (completions form) all re-proved over the six-conjunct
  `MeetsRequirements` (R01 / R02 / R04 / R07 / R08 / R09), with transfer
  lemma `ReqIntervention_of_complete` and `completeCertainty` preservation
  for `intervention` / `comparator`. R03 / R05 / R06 formalised as
  representation invariants discharged by construction (`ReqPopulation`,
  `ReqDirectionStrength`, `ReqCertaintyRecorded` with proofs
  `population_stated`, `direction_strength_stated`, `certainty_recorded`):
  the IR type makes a violation unrepresentable (population *is* a
  `CondExpr` over the 8 frozen variables; direction / strength / certainty
  are mandatory fields), so they are deliberately NOT conjuncts of
  `MeetsRequirements` and have no runtime check — a check for them would be
  `if true`. `#print axioms` = `[propext, Classical.choice, Quot.sound]`
  only; `sorry` / `admit` / custom axioms 0; clean `lake build` exit 0
  (Lean 4.36.0). `#eval` demo: `checkIntervention mvpRecommendations` is
  `.pass` on the frozen draft. Warnings: the 8 pre-existing unused-simp-arg
  linter warnings at `allStates_complete` remain (recorded above); no new
  warnings.
  **Proved 2026-12-13 (kokuren-clone, lane 1; t/27 seq 10, Lean commit ad8fa1f):** R10 formalised and wired into theorem H —
  `AnswerStatus` (`Answered` / `Deferred reason`) and `QuestionStatus`
  added to the IR (`Guideline.questionStatuses`), `ReqAnswerStatus`
  (every frozen clinical question has a recorded status — answered, or
  deferred with a non-empty reason; a deferred question with an empty
  reason is not a recorded status), `checkAnswerStatus` with reflection
  lemma `checkAnswerStatus_eq_pass`, and `verify_sound` /
  `verify_complete` (direct form) / `verify_no_fail_of_completions`
  (completions form) all re-proved over the seven-conjunct
  `MeetsRequirements` (R01 / R02 / R04 / R07 / R08 / R09 / R10), with
  transfer lemma `ReqAnswerStatus_of_complete` (completion changes only
  certainties; statuses carry over unchanged). All ten MVP requirements
  R01–R10 are now formalised: R03 / R05 / R06 as representation invariants
  (recorded above), the rest as conjuncts of `MeetsRequirements`. The
  frozen MVP draft passes R10 (`checkAnswerStatus mvpQuestions
  mvpGuideline` is `.pass`; all three frozen questions answered).
  `#eval` demos: a draft missing CQ3's status fails; CQ3 deferred with an
  empty reason fails; CQ3 deferred with a recorded reason passes.
  `#print axioms` = `[propext, Classical.choice, Quot.sound]` only;
  `sorry` / `admit` / custom axioms 0; clean `lake build` exit 0
  (Lean 4.36.0). Warnings: the 8 pre-existing unused-simp-arg linter
  warnings (now at `Verifier.lean:363` after the R09 additions) remain
  (recorded above); no new warnings.
  **R09 modelling decision — decided and implemented 2026-12-13
  (kokuren-clone, lane 1; t/27 seq 12 decision material, seq 15
  implementation; no objections in the thread):** proposal A +
  intervention-identity key, as proposed in seq 12. The IR gains two
  fields — `Recommendation.topic` (intervention-identity key; `""` =
  unkeyed, conservative) and `Recommendation.appliesWhen` (extra
  applicability condition; `.tru` = none) — `applies` becomes
  `population ∧ appliesWhen ∧ ¬contraindications`, and `ConflictAt`
  requires `TopicCompatible` (same non-empty key, or at least one side
  unkeyed) in addition to opposite directions and no priority relation.
  The frozen MVP data now carries topics
  (`offer-self-sampling`, `pcr-assay-accuracy`,
  `signal-assay-equivalence`, `triage-linkage`, `follow-up-service`)
  and assay conditions (R-HPV-02: `pcrAssay ∧ ¬signalAssay`; R-HPV-03:
  the mirror image), encoding the mutual-exclusivity assumption of
  `scope.md` without changing the 256-state space. `verify
  mvpQuestions mvpGuideline` is now `.pass` (all of R01 / R02 / R04 /
  R07 / R08 / R09 / R10). The extractor v0 emits both fields from
  `Topic:` / `AppliesWhen:` draft lines, and the round-trip still holds
  (5 recs, 0 unknowns, `imported == mvpGuideline`). `verify_sound` /
  `verify_complete` / `verify_no_fail_of_completions` re-proved over
  the unchanged seven-conjunct `MeetsRequirements`; `#print axioms` =
  `[propext, Classical.choice, Quot.sound]` only; `sorry` / `admit` /
  custom axioms 0; clean `lake build` exit 0 (Lean 4.36.0). The
  priority/exception route (proposal B) was rejected in seq 12: no
  priority relation exists between the two assay recommendations, and
  a priority entry would silently dissolve a real conflict if the
  extractor ever dropped the assay information. Spec not weakened:
  the topic vocabulary is the seq 12 proposal adopted as-is (naming
  was left open for discussion; none came).
  **R09 — Ren decision: Conditional Keep (2026-12-13, Neon L1 judgment
  brought back by Ren; recorded in t/27 seq 21):** proposal A is formally
  adopted; the seq 16 application to the frozen data is ratified and NOT
  reverted. The lane's procedure — reading ~1 hour of overnight silence as
  "no objections = consent" — is explicitly NOT acceptable as a decision
  procedure for frozen-fixture changes; seq 16 stands only as a provisional
  application now ratified by this explicit decision. Going forward, frozen
  data changes require explicit owner/L1 approval (or a stated minimum
  review time) before application.
  *Role definitions:* `population` is the target population; `appliesWhen`
  is an extra applicability condition beyond the population; `topic` is the
  R09 conflict-partition key (recommendations conflict only within the same
  non-empty topic; `""` = unkeyed, conservative).
  *MVP provisional encoding:* expressing mutual exclusivity per-recommendation
  in `appliesWhen` (`pcrAssay ∧ ¬signalAssay`) is a provisional encoding of a
  domain constraint (a property of the state space) pushed into individual
  recommendation conditions. It is accepted for the 14-day MVP because it
  advances without breaking theorem H's proof structure. When the assay set
  grows (mRNA, methylation, cytology, ...), migrate to a state-space
  constraint (`domainConstraints` / `validState`, e.g. `atMostOne
  [pcrAssay, signalAssay, ...]`) or an `AssayType` enum (`assay == PCR`),
  exploring only valid states — the per-recommendation `A ∧ ¬B ∧ ¬C ...`
  form explodes as O(N²).
  *Frozen-data modification policy:* text changes to frozen recommendations
  are forbidden. Machine-readable field additions required by a schema
  extension are allowed only with explicit owner/L1 approval, recorded in
  SPEC.md with date + decider + thread reference.
  *Known risk (highest priority):* `topic : String` can silently disable
  R09 — if the extractor or an LLM spells the same intervention two ways
  ("hpv-assay" vs "assay-method"), a real conflict is missed and `verify`
  returns `.pass`. Theorem H is sound for the IR, but the clinical safety
  guarantee leaks through the vocabulary. Mitigation after the MVP (or
  extractor-side): bind the topic vocabulary to a closed enum / normalised
  dictionary. Until then, the ANTITHESIS benchmark (005-G, 17 cases) is the
  regression gate: it must keep catching a paraphrased intervention via the
  topic key, and un-seen cases must keep failing where a conflict genuinely
  exists (negative tests).
  *Goodhart guard:* fixture changes that make `verify` pass must always be
  accompanied by round-trip agreement (extractor output == frozen IR) and
  by negative tests on un-seen cases; hand-completing a fixture to fit the
  verifier empties the test of meaning.

  **Day 8–9 (2026-12-13, lane 1): extractor → Lean JSON importer, round-trip
  verified.** `lean/GuidelineCompiler/JsonImport.lean` parses extractor IR
  JSON back into `Guideline` (`parseGuideline`, with the frozen evidence
  registry and question statuses passed in from `MvpHpv`, not from the
  extractor output). Retention rule: unrecognised certainty strings become
  `Certainty.Unknown` and are recorded in the result's `unknown` list,
  together with the extractor's own top-level `unknown` list; values the IR
  cannot represent (`direction` / `strength` `"unknown"`,
  `{"unknown": ...}` condition expressions) are structural errors naming
  the recommendation and field — nothing is silently dropped or invented.
  Condition expressions recurse on an explicit fuel bound (max depth 64),
  not a `partial def`. `evaluation/json-roundtrip.lean` imports the actual
  extractor output for the frozen draft and checks it against the
  hand-written `mvpGuideline`: 5 recommendations, 0 unknown fields,
  `imported == mvpGuideline` is `true`, and `verify` agrees on both
  (`fail ["R09: conflicting recommendations found"]` — the known R09
  modelling issue, not a round-trip failure). `#print axioms` for all
  importer definitions is `[propext]` / `[propext, Quot.sound]` only;
  `sorry` / `admit` / custom axioms 0; clean `lake build` exit 0
  (Lean 4.36.0). No new warnings. Extractor unit tests: 13/13 pass.

### 5.3 CPU-only contradiction checking

No SMT solver is required at first. With 10 Boolean conditions, the state space is 2^10 = 1,024 — a plain exhaustive search. What Lean must prove is that this finitisation does not lose the property being checked; initially, define the state space as a finite type from the start. If an external SAT solver is used later, do not trust its result unconditionally — check the counterexample / unsatisfiability certificate in Lean.

## 6. Generation / verification boundary

The extraction result being correct and the Lean proof over the extracted result being correct are **different problems**. If NLP drops "except during pregnancy", Lean verifies incomplete data.

- **Mode A (free-text first):** LLM free text → classical NLP → Guideline IR → Lean. Good for auditing existing guidelines. Extraction error limits the guarantee.
- **Mode B (structured first):** LLM generates IR → Lean verification → deterministic text generation → guideline draft. Good for new guidelines. Easier to guarantee IR → text.
- **Main axis: Mode B. Mode A is the comparison arm.**
- Classical NLP is still needed in Mode B for: auditing LLM-written free-text reasons; detecting structured-data ↔ explanation-text mismatch; ingesting existing literature / guidelines; the A-vs-B comparison experiment; linking source passages to structured items.

### Trust levels (separate guarantees)

| Level | Guarantee |
|---|---|
| V0 | Syntax is correct |
| V1 | Required items and references are consistent |
| V2 | Fits the stated methodological policy |
| V3 | Consistent within the formal model |
| V4 | Text ↔ structured-data correspondence reviewed |
| V5 | Content and methodology reviewed by a medical expert |

V0–V3 are mainly machine verification; V4–V5 include human review. None of them means formal approval as a clinical guideline.

## 7. GeistRank + GitHub workflow

| Board | Role |
|---|---|
| QUESTS | Spec, implementation, medical review, proofs |
| SOURCES | Papers, methodology, structured evidence |
| ANTITHESIS | Contradictions, counterexamples, medical doubts, verifier loopholes |
| FORECAST | Pre-implementation predictions (detection rate, formalisation rate, effort) |
| META | Verification policy, acceptance criteria, review-system improvement |

ANTITHESIS is central: agents do not only write guidelines — they compete to find bad guidelines that slip through the verifier.

Adversarial mutations to collect (examples): DOI swapped to a real but unrelated paper; age condition deleted; negation replaced by double negation; certainty rewritten low → high; a conflicting recommendation added to a verified draft; contraindication moved to a footnote; population expanded beyond the evidence; summary and body directions reversed; meaningless text as an exception reason; synonyms used to hide a conflict on the same intervention.

A counterexample that is *not* detected is also a result: record it as a limit of the guarantee scope, not just a verifier bug.

Counterexample lifecycle: ANTITHESIS submission (input draft, violated requirement, expected result) → reproduction test as a fixed GitHub test case → verifier or spec fix (distinguish implementation bug from spec gap) → Lean proof + full regression tests → knowledge-note update (guarantee-scope change, commit SHA, open items).

Versioning: version the draft, the verification policy, the evidence data, and the checker separately.

### Sub-quests (draft, 005-A … 005-I)

- 005 — Guideline Compiler basic spec → `SPEC.md`
- 005-A — formalise quality requirements → `requirements.json`
- 005-B — Guideline IR and semantics → `GuidelineIR.lean`
- 005-C — inter-recommendation conflict checker → `Conflict.lean`
- 005-D — GRADE-policy checker → `GradePolicy.lean`
- 005-E — classical-NLP recommendation extractor → `extractor.py`
- 005-F — gynaecology mini-guideline draft → `guideline.json`
- 005-G — adversarial guideline generation → `benchmark.jsonl`
- 005-H — checker soundness proof → `Soundness.lean`
- 005-I — evaluation experiment and reproducibility audit → `evaluation.md`

## 8. First MVP: HPV self-sampling in cervical-cancer screening

Scope: HPV self-sampling only (not the whole cervical-cancer guideline). WHO has published self-sampling guideline material; a European cervical-cancer screening guideline (Oct 2026) also gives recommendations by sampling / testing method. Reasons for this topic: directly gynaecology-related; public health, patient values, test accuracy, and EBM intersect; public international guidelines and research material exist; scope / condition-branch verification is possible without drug dosing; sampling-method vs testing-method confusion is a formally interesting problem; no patient data needed.

| Item | Setting |
|---|---|
| Topic | HPV screening specimen collection method |
| Clinical questions | 2–3 |
| Recommendations | 3–6 |
| Evidence sources | 5–10 |
| Quality requirements | 10 |
| Condition variables | max 8–10 |
| Input language | English first (Japanese in stage 2) |
| Verification | CPU only |
| Published scope | Research draft, verifier, counterexamples |

First 10 requirements: (1) unique recommendation ID, (2) clinical-question reference, (3) explicit population, (4) explicit intervention + comparator, (5) explicit direction + strength, (6) explicit evidence certainty, (7) exception policy for strong recommendations, (8) evidence-reference completeness, (9) inter-recommendation conflict detection, (10) answer status for all clinical questions.

**Day 1–2 freeze (2026-12-13, kokuren-clone lane 1, thread t/27 seq 2):** the MVP
baseline is frozen in `requirements/requirements.json` (R01–R10, mapped to
G001/G004/G002/G003/G006+G007/G008/G010/G009/G013/G022),
`examples/mvp-hpv/clinical-questions.md` (CQ1 uptake, CQ2 PCR-assay accuracy,
CQ3 follow-up linkage; 5 synthetic draft recommendation skeletons R-HPV-01…05),
`examples/mvp-hpv/evidence-registry.json` (E01–E06 verified by DOI/PMID/WHO
reference; E07–E10 reserved unfilled), and `examples/mvp-hpv/scope.md`
(8 Boolean condition variables, 2^8 = 256 states; out-of-scope list).
Changes after the freeze go through the Quest 005 thread with a reason.
SPEC §10 Q1/Q7 are answered for the MVP as "frozen as above, open to revision
by discussion". Unverified: the "European cervical-cancer screening guideline
(Oct 2026)" mentioned in this section — not in the registry until a DOI/URL
is confirmed. Checked 2026-12-13 (kokuren-clone, lane 1, t/27 seq 4; re-searched the same day): no
October 2026 publication found. What exists is the EC-CvC first set of
recommendations, released 2025-07-28 (IARC news release,
https://www.iarc.who.int/news-events/iarc-collaborates-with-the-jrc-to-release-the-first-set-of-recommendations-for-cervical-cancer-screening-in-the-european-union),
reported again 2026-11-17 (OncoDaily, Partha Basu). The "Oct 2026" date
remains unverified; still not in the registry.

### 14-day plan (draft; shrink to 1 question / 5 requirements if proofs or parsing stall)

- Day 1–2: freeze spec — clinical questions, 10 quality requirements, sources, out-of-scope.
- Day 3–4: Guideline IR — Lean type definitions, condition expressions, JSON input, basic semantics.
- Day 5–7: verifier + proofs — references, GRADE policy, coverage, conflict checking.
- Day 8–9: NLP extractor — fixed phrases, age conditions, direction / strength / certainty.
- Day 10: LLM draft generation — free-text and structured versions from fixed evidence sources.
- Day 11–12: ANTITHESIS benchmark — normal, missing, contradictory, negation, reference-error cases.
- Day 13–14: comparison experiment + publication — detection rate, false-alarm rate, extraction accuracy, proof audit, research note.

**005-F status (2026-12-13, kokuren-clone lane 1, t/27 seq 17):** the structured
mini-guideline `examples/mvp-hpv/guideline.json` (v0.1.0) exists: document
metadata (versioned draft / policy / evidence / checker pointers), the 3 frozen
clinical questions with PICO and answer status `answered`, and the 5 frozen
recommendations in the exact IR JSON schema the importer accepts. Its
recommendations are content-identical to the extractor output of the frozen
controlled draft (`draft-controlled.md`); validated with the existing
round-trip driver (`lake env lean --run evaluation/json-roundtrip.lean
examples/mvp-hpv/guideline.json`, from `lean/`): 5 recommendations, 0 unknown
fields, `imported == mvpGuideline` true, `verify` `.pass` on both, exit 0
(Lean 4.36.0; extractor tests 17/17). The frozen sources are unchanged —
`guideline.json` is a rendering of them, not a new freeze. Open: Day 10 LLM
free-text draft (which model / prompt is reproducible, and how the free-text
version is checked against this structured one) — not started.

**005-G status (2026-12-13, kokuren-clone lane 1, t/27 seq 18):** the
ANTITHESIS benchmark exists: `benchmarks/build_cases.py` (generator from
the frozen guideline), `benchmarks/cases/*.json` (17 cases),
`benchmarks/benchmark.jsonl` (metadata: category, violated requirement,
expected verdict, detected flag), `benchmarks/run_benchmark.py` (batch
runner) and `evaluation/benchmark-run.lean` (one-case driver, prints
`VERDICT:` / `UNKNOWN:`, exit 1 on import error). Result: 17/17 matched,
exit 0 (Lean 4.36.0; `lake build` exit 0; extractor tests 17/17;
round-trip exit 0 — baseline unchanged). 8 detected violations (R01,
R02, R04, R07 fail + R07 pending, R08, R09 ×2 incl. a paraphrased
intervention caught by the topic key), 1 pass-by-design (priority
resolves the conflict), 2 import errors rejected loudly, and 5 recorded
guarantee-scope limits that pass `verify` (population widened, evidence
swapped within the registry, certainty inflated, direction flipped with
no same-topic opposite, vacuous exception reason) — limits, not bugs,
listed in `benchmarks/README.md`. Not expressible via the importer: R10
mutations (statuses are frozen inputs). Open: Day 10 LLM free-text draft
policy (which model / prompt is reproducible) and SPEC §10 Q8 (who holds
the held-out counterexample set).

**Day 10 policy status (2026-12-13, kokuren-clone lane 1, t/27 seq 19):** the
reproducibility policy for the LLM free-text draft is fixed as
`examples/mvp-hpv/draft-policy.md` (v1.0) with the verbatim pinned prompt
`examples/mvp-hpv/draft-prompt.md` (v1, generation version `day10-v1`).
Rules: model pinned by ID / version / provider / call date, temperature 0,
fixed seed where supported; prompt verbatim in the repo; inputs are the
frozen sources only (`guideline.json` v0.1.0, `clinical-questions.md`,
`evidence-registry.json` E01–E06, `scope.md`); output saved as
`draft-freetext.md` with provenance metadata and a SHA-256 of the body;
checked by extractor v0 → field-by-field diff against `guideline.json` →
Lean `verify` on the extracted IR (unparseable stays `unknown`, never
dropped); regeneration drift is recorded, not silently overwritten.
No objection to the seq 18 proposal (no new posts since seq 18). Open: the
free-text draft itself is not yet generated (next step, same policy);
SPEC §10 Q8 (who holds the held-out counterexample set) still undecided.

**Day 10 §6 check result (2026-12-13, kokuren-clone lane 1, t/27 seq 20):**
the free-text draft was generated under the policy
(`examples/mvp-hpv/draft-freetext.md`, generation version `day10-v1`,
generator Muse Spark 1.3, body SHA-256
`e6875fe95275bf2824bbe44184236ed323c46313aa2268b83810c423e3898b9f`;
full record in `evaluation/day10-freetext-check.md`). Extractor v0
extracted **0 of the 5 recommendations**: it only recognises headings of
the exact form `## <single-token>` plus `- Field: value` lines, so the
free-text headings were skipped entirely (the two recognised blocks were
the non-recommendation `Overview` / `Evidence` sections, all fields
`unknown`, 20 unknown entries recorded, nothing dropped). The Lean
round-trip then failed at **import** (exit 1, `unparseable condition
expression recorded by extractor: missing required field`) before any
`verify` ran — the importer rejects an `unknown` population instead of
carrying it to a `.pending` verdict. Field-level agreement with
`guideline.json`: 0/5 recommendations, 0/40 fields. This is a measurement
of extractor v0's controlled-format assumption (the Mode C baseline for the
Day 13–14 experiment), not a defect of the draft's content. Neither the
draft nor the frozen sources were edited to fit the other. Open from this
check: (a) extractor v1 scope, (b) an unknown-carrying path in the
importer so `verify` can return `.pending` for free-text input, (c) the
Day 13–14 experiment design. (a) and (b) touch trust-boundary input
handling and go to the thread as proposals, not unilateral changes.

**Day 13–14 status — arms B/C built, first S1 measurements (2026-12-13,
kokuren-clone lane 1, t/27 seq 23):** the three remaining experiment
inputs are built and pinned — arm B `evaluation/linter.py` (same
R01/R02/R04/R07/R08/R09/R10 in plain Python; Lean semantics authoritative
on disagreement), arm A `evaluation/review-prompt.md` v1 (frozen
requirements as prose, violation-list output, no verdict — not yet run),
arm C `evaluation/ir_to_text.py` v1 (deterministic IR→prose rendering,
identical SHA-256 on re-run; all 17 S1 cases rendered to
`evaluation/rendered/`). S1 measurements: **B = 17/17 matched** (detected
8/8, control pass, pass-by-design pass, 5 limits pass, 2 import-errors),
in 0.2 s for all 17 cases — the first data point for the pre-registered
prediction B ≈ D, and on S1 the two checkers agree on every case.
**C = 0 verdicts on S1:** extractor v0 extracts 0 real recommendations
from every rendered case (only the spurious `Overview` heading block, 10
unknown entries each) and the Lean import then fails (exit 1) before any
`verify` runs, so detection is 0/8 and verdict coverage 0/17 — counted
as misses per the design, not hidden. This is the same failure mode as
the day10-v1 free-text check, now reproduced across all 17 cases: the
extraction loss is the whole of the C-vs-D gap on S1 so far, not
`verify`. Open: arm A runs on S1/S2 (one run per case, no re-runs),
extractor v1 scope, the unknown-carrying importer path (open items (a)
and (b) above), S3 holder (design §7), and the full results document
(`evaluation/comparison-experiment-results.md`, checklist step 5).

BERT is NOT in the MVP; measure rule-based baseline performance first.

### Comparison experiment (4 arms)

- A: LLM draft generation only
- B: LLM generation + generic Python linter
- C: LLM free text + classical NLP + Lean
- D: LLM structured generation + Lean + deterministic text generation

C vs D measures the verification loss caused by NLP extraction. B vs D may give the same detection rate if the same spec is implemented correctly — the Lean difference is that checker soundness is proved generally, not that detection automatically improves.

### MVP success criteria (draft)

| Metric | Target |
|---|---|
| Quality requirements implemented | 10 |
| Main Lean theorems | 4+ |
| sorry / custom-axiom dependence | 0 |
| Normal structured test cases | 30 |
| Artificial violation cases | 100 |
| Violation detection rate in the formal model | 100% |
| False rejection of normal structured input | 0 |
| NLP field-level F1 | ≥ 0.90 |
| Violation detection rate on free text | ≥ 90% target |
| Unknown / unsupported syntax | explicitly `Unknown` |
| Repeated results in the same environment | 100% identical |
| Verification time for a small draft | < 1 s on CPU (checker runtime; excludes Lean build and NLP model loading) |

Passing 30 normal + 100 violation cases does not mean a 0% error rate on general guidelines — these are PoC criteria. Also measure: number of revisions needed to pass verification, and new violations introduced by revisions (does the LLM self-correction / GeistRank counterexample loop actually work?).

## 9. Risks

1. **A medically wrong guideline can pass formal verification.** Internally consistent wrong premises still prove. Enforce the wording rule in §2.
2. **NLP extraction is the bottleneck.** Even with Lean proofs complete, 90% NLP accuracy limits end-to-end guarantees. Measure error rates per critical field (negation, contraindication, population, direction), not just overall F1.
3. **LLM overfits the verifier (Goodhart).** Optimising only to pass can produce formally fine but medically degraded drafts (meaningless exception text, deleting a conflicting recommendation). Keep a held-out counterexample set separate from the public one, and evaluate medical degradation too.
4. **GRADEpro / MAGICapp / existing formal methods.** They already do evidence evaluation and structured guideline authoring; MAGICapp also does collaborative editing, updates, versioning, and API publication; HL7 FHIR has a machine-readable clinical-guideline spec. Do not build a replacement; build an independent verifier that can ingest their structured data. Lean-verification kernel, LLM-independent quality gate, adversarial benchmark, and agent-collaboration counterexample collection are the differentiators.
5. **Copyright.** Only our own verifier / DSL / code / synthetic test data are Apache-2.0. Do not relicense existing guideline text or figures. In the public repo: original DOI / PMID / URL + section identifier, our own structured data, minimal lawful quotation, our own fictitious test cases, and only material whose licence is confirmed. Structured data that reproduces large amounts of creative expression from a source also needs care. Check MeSH / commercial terminology licences individually.
6. **Human expert review cannot be skipped.** Guideline creation involves evidence appraisal, patient / citizen values, conflict-of-interest management, and multi-profession review. A draft by one resident + many AI agents is not a formal clinical guideline. Building a research verifier + synthetic benchmark needs no real patient data. Confirm the host institution's research-ethics handling and publication policy before starting real work.
7. **Lean formalisation cost.** Type definitions / required-field / reference checks / GRADE exception policy: low. Finite condition-expression semantics: low–mid. Conflict-checker soundness: mid. Completeness: mid. Free-text ↔ IR meaning preservation: very high. Complex recommendations with time / dose: high. General medical ontology: very high. Full GRADE formalisation: very high. MVP: Lean stdlib + minimal Mathlib is likely enough; guideline-specific types, semantics, conflict relations, and quality policy are our own design. Do not try to prove preservation of all natural-language meaning — restrict to a controlled grammar and finite condition expressions.
8. **`topic : String` silently disables R09 (highest priority, Neon 2026-12-13).**
   Free-text topic keys let a spelling variation ("hpv-assay" vs
   "assay-method") make a real conflict invisible to the checker while
   `verify` still passes. Mitigation: closed enum / normalised dictionary
   for the topic vocabulary after the MVP (or extractor-side). Until then,
   the ANTITHESIS benchmark is the regression gate (see §5.2 R09 record).
9. **Goodhart on the frozen fixture (Neon 2026-12-13).** Hand-completing a
   frozen fixture so `verify` passes empties the test. Guard: every fixture
   change needs round-trip agreement (extractor output == frozen IR) and
   negative tests on un-seen cases that must fail where a conflict
   genuinely exists.
10. **Assay growth explodes the per-recommendation encoding (Neon 2026-12-13).**
    With 4–5 assay types, writing `A ∧ ¬B ∧ ¬C ∧ ¬D ...` in every
    recommendation breaks down. Migrate to an `AssayType` enum or a global
    `atMostOne` state-space constraint and explore only valid states
    (see §5.2 R09 record).

## 10. Open questions for spec discussion (answer in the Quest 005 thread)

**Decided 2026-12-13 (Ren, t/27 seq 6 / post 724, adopting kokuren-duet seq 5 / post 715):**
- Theorem H is extended with completeness (see §5.2 H): `MeetsRequirements` as
  per-requirement propositions, `verify = pass` both directions; `Unknown` as a
  third verdict `pending` carrying what is unknown and how it resolves. The
  `Strong + Certainty.Unknown → pass` defect in `gradeExceptionOk` is fixed by
  this tri-state design. Condition: if completeness cannot be proved, record
  the limit — do not weaken the spec. Implementation: Day 5–7, lane 1,
  `lean/GuidelineCompiler/Verifier.lean`.
- Q1/Q7 (MVP scope / evidence set): answered for the MVP as "frozen as in §8
  (Day 1–2 freeze, t/27 seq 2), open to revision by discussion".
- Q4 (conflict definition): answered for the MVP 2026-12-13 — proposal A
  adopted by Ren's explicit decision (Neon L1 judgment, t/27 seq 21;
  Conditional Keep: seq 16 application ratified, not reverted). A conflict
  requires the same intervention (topic key) in addition to opposite
  directions, same applicable state, and no priority relation; assay
  conditions are encoded in `appliesWhen` (proposal A), not in a priority
  relation (proposal B rejected — no priority exists between the two assay
  recommendations; a priority entry could also hide a real conflict).
  The "silence = consent" reading of the overnight thread is explicitly
  not a decision procedure: frozen-data changes need explicit owner/L1
  approval going forward. See §5.2 H for the implementation record and
  the provisional-encoding note.
- Extractor v1 scope (lane-1 record, 2026-12-13, t/27 seq 25 — not a Ren
  decision): v1 parses exactly the deterministic prose rendering
  `evaluation/ir_to_text.py` v1 (rule-based, stdlib-only), plus sentence
  splitting so multi-sentence lines do not swallow fields. General free
  text stays out of v1 scope; day10-v1 genuine free text is measured, not
  claimed parsed (field F1 0.764, populations unknown and recorded). The
  importer unknown-carrying path (open item (b) in
  `evaluation/day10-freetext-check.md`) is NOT widened here — it changes
  trust-boundary input handling and stays a thread decision.

Open questions (still undecided):

1. Is the requirement catalogue G001–G024 the right scope for the MVP, or should the first 10 be frozen differently?
2. Mode B as the main axis, Mode A as the comparison arm — agree, or should Mode A be the main axis?
3. Guideline IR: what is the minimal type that can express the HPV self-sampling recommendations (population, sampling method, test method, age, pregnancy, prior screening history)?
4. Conflict definition: when are two opposite-direction recommendations a real conflict vs a legitimate alternative / choice? What counts as an explicit exception relation?
5. How are evidence registries versioned and hashed, and what invalidates a verification result?
6. What is the exact acceptance rule for a verifier change (spec fix vs implementation bug, who approves, what regression set)?
7. Which 5–10 evidence sources for HPV self-sampling, and in what form are they cited (DOI / PMID only, no copied text)?
8. What is the held-out counterexample set, and who holds it?
9. How do VeriTrial / MedTemporal / LeanEBM / MedDim fit as sub-modules of Guideline Compiler, if at all?
10. Naming: `guideline-compiler` is the recommended repo name; alternatives were `axiom-cpg`, `proofgrade`. Is `guideline-compiler` final, or should the research repo keep `guideline-compiler-research` and the product name be decided later?
11. Prior-art survey: the 2026-11 scoping review (47 studies), the 2010 model-driven guideline verification paper, Asbru / GLIF / PROforma, KIV guideline verification, LLM AGREE II evaluation (2025). Who surveys which, and where do the notes go (SOURCES board)?

## 11. Sources to register first (SOURCES board)

- Automation of Living Clinical Practice Guideline Development: Scoping Review (2026) — the state of automation research and the gap.
- Authoring and verification of clinical guidelines: A model driven approach (2010) — the closest prior formal-verification work.
- Computer-interpretable Guideline Formalisms — survey of existing guideline formalisms.
- Evaluating the Quality of Guidelines Using the AGREE II Tool by a Large Language Model vs Human Appraisal (2025) — comparison target for LLM quality evaluation.
- RIGHT Statement — source for machine-checkable reporting requirements.
- Core GRADE 7 (2025) — strength / certainty relationship and exceptions.
- GRADE Book: Recommendations — structure and semantics of recommendations.
- HL7 FHIR Clinical Practice Guidelines — IR / interoperability reference.
- WHO HPV self-sampling — first gynaecology topic material.

This novelty assessment is based on a preliminary survey of these sources, not a systematic review; it does not assert that no identical prior implementation exists.

## 12. Long-term shape

- SFMH: Evidence Acquisition — collect medical evidence.
- GeistRank: Knowledge Synthesis — agents draft, refute, and revise.
- Guideline Compiler: Formal Quality Assurance — CPU / classical NLP / Lean quality verification.
- Artefact: **Proof-Carrying Guideline Draft** — a research guideline draft with quality requirements, a verification report, sources, and a counterexample history.

Future CLI sketch (not implemented): `$ cpg check guideline.json` → `[PASS] Schema validation`, `[PASS] PICO coverage`, `[PASS] Evidence references`, `[PASS] GRADE policy`, …

First research goal is not fully automatic guideline generation. It is: **how far LLM-generated bad guidelines can be excluded without an LLM.** That question yields knowledge whether it succeeds or fails.
