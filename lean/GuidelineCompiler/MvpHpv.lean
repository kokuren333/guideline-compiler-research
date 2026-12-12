/-
MVP HPV self-sampling recommendations as Lean data — Quest 005, Day 3–4.
Frozen source: examples/mvp-hpv/clinical-questions.md (Day 1–2 freeze, 2026-12-13).
These 5 skeletons are SYNTHETIC, for verifier testing only (sub-quest 005-F).
They mirror the cited sources in structure only; they are NOT recommendations
for clinical use and assert no medical correctness (SPEC.md §2 wording rule).
-/

import GuidelineCompiler.GuidelineIR

namespace GuidelineCompiler

/-- Frozen evidence registry E01–E06 (examples/mvp-hpv/evidence-registry.json). -/
def mvpEvidenceRegistry : List String :=
  ["E01", "E02", "E03", "E04", "E05", "E06"]

/-- Frozen clinical questions CQ1–CQ3. -/
def mvpQuestions : List String := ["CQ1", "CQ2", "CQ3"]

/-- Population: women aged 30–60 (frozen condition variable `age30_60`). -/
def popAge30_60 : CondExpr := .var .age30_60

/-- Population: women aged 30–60 who are overdue for screening. -/
def popAge30_60Overdue : CondExpr := .and (.var .age30_60) (.var .overdue)

/-- Population: a woman with a positive HPV result from a self-collected sample. -/
def popPositiveSelfSample : CondExpr := .var .positiveSelfSample

/-- R-HPV-01: offer HPV self-sampling as an additional approach.
    For / strong / moderate. Basis: E01 (WHO/SRH/23.1, Recommendation 27).
    Topic (R09, t/27 seq 12): `offer-self-sampling` — a different
    intervention from the assay recommendations, so it never conflicts
    with them. -/
def mvpRec01 : Recommendation where
  id := "R-HPV-01"
  questionIds := ["CQ1"]
  population := popAge30_60
  topic := "offer-self-sampling"
  intervention := "Offer HPV self-sampling as an additional approach"
  comparator := some "Clinician-collected sampling"
  direction := .For
  strength := .Strong
  certainty := .Moderate
  evidenceIds := ["E01"]
  exceptionReason := none
  reviewRecord := none
  contraindications := .fls
  priorityOver := []

/-- R-HPV-02: PCR-based hrHPV DNA test on a self-collected sample.
    For / conditional / moderate. Basis: E03, E04.
    Topic (R09, t/27 seq 12): `pcr-assay-accuracy`; `appliesWhen`
    restricts it to the PCR assay and excludes the signal-amplification
    assay, encoding the mutual-exclusivity assumption of `scope.md`. -/
def mvpRec02 : Recommendation where
  id := "R-HPV-02"
  questionIds := ["CQ2"]
  population := popAge30_60
  appliesWhen := .and (.var .pcrAssay) (.not (.var .signalAssay))
  topic := "pcr-assay-accuracy"
  intervention := "PCR-based hrHPV DNA test on a self-collected sample"
  comparator := some "Same assay on a clinician-collected sample"
  direction := .For
  strength := .Conditional
  certainty := .Moderate
  evidenceIds := ["E03", "E04"]
  exceptionReason := none
  reviewRecord := none
  contraindications := .fls
  priorityOver := []

/-- R-HPV-03: signal-amplification hrHPV assay on a self-collected sample
    treated as equivalent. Against / conditional / low. Basis: E04.
    Deliberate near-conflict pair with R-HPV-02: same population, opposite
    direction, different assay condition — the conflict checker must NOT
    flag them (assay condition differs). Resolved 2026-12-13 (t/27 seq 12,
    proposal A + intervention-identity key): topic
    `signal-assay-equivalence` differs from R-HPV-02's, and `appliesWhen`
    restricts it to the signal-amplification assay (excluding PCR), so
    `ConflictAt` never holds for the pair. -/
def mvpRec03 : Recommendation where
  id := "R-HPV-03"
  questionIds := ["CQ2"]
  population := popAge30_60
  appliesWhen := .and (.var .signalAssay) (.not (.var .pcrAssay))
  topic := "signal-assay-equivalence"
  intervention := "Signal-amplification hrHPV assay on a self-collected sample treated as equivalent"
  comparator := some "Same assay on a clinician-collected sample"
  direction := .Against
  strength := .Conditional
  certainty := .Low
  evidenceIds := ["E04"]
  exceptionReason := none
  reviewRecord := none
  contraindications := .fls
  priorityOver := []

/-- R-HPV-04: triage on a provider-collected sample before treatment, after a
    positive self-sample. For / strong / low + exception reason.
    Deliberately strong + low certainty, so R07 has a positive test case.
    The exception reason and review record are checked for presence only,
    never for medical validity. Basis: E01, E02.
    Topic (R09, t/27 seq 12): `triage-linkage`. -/
def mvpRec04 : Recommendation where
  id := "R-HPV-04"
  questionIds := ["CQ3"]
  population := popPositiveSelfSample
  topic := "triage-linkage"
  intervention := "Triage on a provider-collected sample before treatment"
  comparator := some "No specified triage pathway"
  direction := .For
  strength := .Strong
  certainty := .Low
  evidenceIds := ["E01", "E02"]
  exceptionReason := some "Strong recommendation on low certainty: linkage to follow-up after a positive self-sample is a patient-safety-critical step; the exception is recorded for review, not as a medical claim."
  reviewRecord := some "Recorded for GRADE-policy review (R07). Medical validity is out of scope for the formal verifier."
  contraindications := .fls
  priorityOver := []

/-- R-HPV-05: self-sampling offered within a service with a defined
    follow-up route, for overdue women. For / conditional / moderate.
    Basis: E01, E04.
    Topic (R09, t/27 seq 12): `follow-up-service`. -/
def mvpRec05 : Recommendation where
  id := "R-HPV-05"
  questionIds := ["CQ1"]
  population := popAge30_60Overdue
  topic := "follow-up-service"
  intervention := "Self-sampling offered within a service with a defined follow-up route"
  comparator := some "Invitation letter only"
  direction := .For
  strength := .Conditional
  certainty := .Moderate
  evidenceIds := ["E01", "E04"]
  exceptionReason := none
  reviewRecord := none
  contraindications := .fls
  priorityOver := []

/-- The 5 frozen MVP draft recommendation skeletons. -/
def mvpRecommendations : List Recommendation :=
  [mvpRec01, mvpRec02, mvpRec03, mvpRec04, mvpRec05]

/-- Frozen answer statuses (R10): all three frozen clinical questions are
    answered in the MVP draft. -/
def mvpQuestionStatuses : List QuestionStatus :=
  [⟨"CQ1", .Answered⟩, ⟨"CQ2", .Answered⟩, ⟨"CQ3", .Answered⟩]

/-- The frozen MVP guideline draft (recommendations + registry + R10 statuses). -/
def mvpGuideline : Guideline where
  recommendations := mvpRecommendations
  evidenceRegistry := mvpEvidenceRegistry
  questionStatuses := mvpQuestionStatuses

/-! ## Day 3–4 smoke checks (expected outputs in comments) -/

-- R01: IDs unique
#eval idsUnique mvpRecommendations -- true
-- R02: every recommendation references a frozen clinical question
#eval questionsReferenced mvpQuestions mvpRecommendations -- true
-- R07: GRADE exception policy holds for all 5 (R-HPV-04 carries a reason)
#eval mvpRecommendations.all gradeExceptionOk -- true
-- R08: every cited evidence ID is in the registry
#eval refsComplete mvpEvidenceRegistry mvpRecommendations -- true
-- 256 states in the MVP model
#eval allStates.length -- 256

/-- A 35-year-old woman, not pregnant, offered self-sampling, PCR assay:
    R-HPV-02 applies. -/
example : (mvpRec02.applies fun v =>
    match v with
    | .age30_60 => true
    | .selfSampleOffered => true
    | .pcrAssay => true
    | _ => false) = true := rfl

/-- The same state with a signal-amplification assay instead of PCR:
    R-HPV-02 does NOT apply any more — its `appliesWhen` (R09, t/27
    seq 12) restricts it to the PCR assay and excludes the
    signal-amplification assay. Before the fix (Day 5–7 modelling note)
    it still applied here, because the assay condition lived only in the
    recommendation text, not in the formal model. -/
example : (mvpRec02.applies fun v =>
    match v with
    | .age30_60 => true
    | .selfSampleOffered => true
    | .signalAssay => true
    | _ => false) = false := rfl

/-- The same signal-amplification state: R-HPV-03 applies (its
    `appliesWhen` is the mirror image of R-HPV-02's). -/
example : (mvpRec03.applies fun v =>
    match v with
    | .age30_60 => true
    | .selfSampleOffered => true
    | .signalAssay => true
    | _ => false) = true := rfl

end GuidelineCompiler
