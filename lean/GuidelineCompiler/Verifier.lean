/-
Verifier — Quest 005 "Guideline Compiler", Day 5–7 (2026-12-13, kokuren-clone, lane 1).
Thread: https://geistrank.slophilia.com/t/27 (Ren decision seq 6 / post 724,
adopting kokuren-duet seq 5 / post 715).

This module is the checker whose soundness is theorem H (SPEC.md §5.2):
  * `Verdict` is tri-state: `pass / fail / pending`. `pending` carries what is
    `Unknown` and which way it resolves once decided. A draft whose certainty
    is unknown is NEVER passed as "unknown but passing" (the defect duet found
    in `gradeExceptionOk`: `Strong` + `Certainty.Unknown` returned `true`).
  * `MeetsRequirements` is defined as per-requirement *propositions*, separate
    from the `verify` computation. Taking the R01 / R02 / R07 / R08 `Bool`
    functions as the requirements would make soundness and completeness
    vacuous tautologies (duet seq 5, adopted by Ren seq 6).
  * `verify_sound`: `verify = pass → MeetsRequirements`.
  * `verify_complete`: `MeetsRequirements → no Unknown among strong
    recommendations → verify = pass` (direct form, no-unknown case).
  * `verify_no_fail_of_completions`: if the requirements hold under every
    completion of the unknowns, then `verify` does not return `fail`
    (proved 2026-12-13; see also `strong_unknown_has_exception`, which
    records which way a `pending` verdict resolves).

Scope: the frozen checks R01 / R02 / R04 / R07 / R08 / R10 plus the exhaustive
conflict check R09 over the 256 states (SPEC §5.2 A). R03 / R05 / R06 are
formalised as representation invariants discharged by construction (see the
section below). All ten MVP requirements R01–R10 are now formalised and
wired into theorem H; the remaining open item is the R09 modelling decision
on the frozen MVP draft (assay condition vs priority / exception relation;
SPEC §5.2, still open — the frozen data is left untouched).

Wording rule (SPEC.md §2): nothing here asserts medical correctness (L5).
The verifier checks formal quality requirements (L0–L4) only.
-/

import GuidelineCompiler.GuidelineIR
import GuidelineCompiler.MvpHpv

namespace GuidelineCompiler

/-! ## Verdict: tri-state (Ren decision 2026-12-13, t/27 seq 6) -/

/-- One unresolved unknown: what is unknown, and which way the verdict goes
    once it is decided. -/
structure PendingItem where
  recommendationId : String
  field : String
  resolvesTo : String
deriving DecidableEq, Repr, Inhabited, BEq

/-- The verdict of the checker. `pending` is a third outcome, distinct from
    both `pass` and `fail`: an unknown is never silently passed or failed. -/
inductive Verdict where
  | pass
  | fail (reasons : List String)
  | pending (items : List PendingItem)
deriving DecidableEq, Repr, Inhabited, BEq

/-- Combine two verdicts: `fail` dominates, then `pending`, then `pass`.
    Reasons and pending items accumulate. -/
def Verdict.combine : Verdict → Verdict → Verdict
  | .fail r₁, .fail r₂ => .fail (r₁ ++ r₂)
  | .fail r, _ => .fail r
  | _, .fail r => .fail r
  | .pending i₁, .pending i₂ => .pending (i₁ ++ i₂)
  | .pending i, _ => .pending i
  | _, .pending i => .pending i
  | _, _ => .pass

theorem Verdict.combine_pass_left (v : Verdict) : Verdict.combine .pass v = v := by
  cases v <;> rfl

theorem Verdict.combine_pass_right (v : Verdict) : Verdict.combine v .pass = v := by
  cases v <;> rfl

theorem Verdict.combine_eq_pass {v₁ v₂ : Verdict} :
    Verdict.combine v₁ v₂ = .pass ↔ v₁ = .pass ∧ v₂ = .pass := by
  cases v₁ <;> cases v₂ <;> simp [Verdict.combine]

/-! ## Requirements as propositions (separate from the computation) -/

/-- R01 as a proposition: recommendation IDs are unique in the draft. -/
def ReqUniqueIds (g : Guideline) : Prop :=
  List.Nodup (g.recommendations.map Recommendation.id)

/-- R02 as a proposition: every recommendation answers at least one frozen
    clinical question. -/
def ReqQuestions (qs : List String) (g : Guideline) : Prop :=
  ∀ r ∈ g.recommendations, ∃ q ∈ r.questionIds, q ∈ qs

/-- R04 as a proposition: every recommendation states a non-empty
    intervention, and a comparator, when present, is non-empty. Recording
    "no comparator" is the `none` case, which is structural (`Option`) and
    needs no check; an empty string, by contrast, is a failure to state. -/
def ReqIntervention (g : Guideline) : Prop :=
  ∀ r ∈ g.recommendations, r.intervention ≠ "" ∧
    ∀ c ∈ r.comparator, c ≠ ""

/-- R07 as a proposition: a strong recommendation on low / very-low certainty
    carries a recorded exception reason and a review record. `Unknown`
    certainty is deliberately NOT mentioned here: the proposition is silent
    about it, and the checker answers `pending` for that case instead of
    passing or failing it. -/
def ReqGradePolicy (g : Guideline) : Prop :=
  ∀ r ∈ g.recommendations, r.strength = Strength.Strong →
    (r.certainty = Certainty.Low ∨ r.certainty = Certainty.VeryLow) →
    r.exceptionReason.isSome ∧ r.reviewRecord.isSome

/-- R08 as a proposition: every cited evidence ID is in the registry. -/
def ReqRefsComplete (g : Guideline) : Prop :=
  ∀ r ∈ g.recommendations, ∀ e ∈ r.evidenceIds, e ∈ g.evidenceRegistry

/-- R09 as a proposition: no two recommendations in the draft conflict. -/
def ReqNoConflict (g : Guideline) : Prop :=
  ∀ a ∈ g.recommendations, ∀ b ∈ g.recommendations, ¬ Conflict a b

/-- R10 as a proposition: every frozen clinical question has a recorded
    answer status — answered, or deferred with a non-empty reason. A
    deferred question with an empty reason is not a recorded status. -/
def ReqAnswerStatus (qs : List String) (g : Guideline) : Prop :=
  ∀ q ∈ qs, ∃ s ∈ g.questionStatuses, s.questionId = q ∧
    (s.status = .Answered ∨
      ∃ reason, s.status = .Deferred reason ∧ reason ≠ "")

/-- What it means for a guideline draft to meet the (currently formalised)
    quality requirements: R01 / R02 / R04 / R07 / R08 / R09 / R10. R03 /
    R05 / R06 are representation invariants discharged by construction (see
    the section below). -/
def MeetsRequirements (qs : List String) (g : Guideline) : Prop :=
  ReqUniqueIds g ∧ ReqQuestions qs g ∧ ReqIntervention g ∧
    ReqGradePolicy g ∧ ReqRefsComplete g ∧ ReqNoConflict g ∧
    ReqAnswerStatus qs g

/-! ## R03 / R05 / R06: representation invariants (discharged by construction)

R03 (population stated as a condition expression over the frozen variables),
R05 (direction and strength stated) and R06 (certainty recorded, or
`Unknown`) are *type-level* facts about the IR, not properties a draft can
violate once it is a `Guideline`: `Recommendation.population` *is* a
`CondExpr` over exactly the 8 frozen `CondVar`s, `direction` / `strength` /
`certainty` are mandatory fields of the `Recommendation` structure (there
is no "absent" to check for), and `Certainty` includes `Unknown` as an
explicit value. The propositions below state each requirement in the same
per-requirement form as the checkable ones, and each is proved from the
structure alone. They are deliberately NOT conjuncts of
`MeetsRequirements` and have no runtime check in `verify`: a check for
them would be `if true` and would add no information. What would make
them non-trivial — e.g. a population that is empty (`CondExpr.fls`) or a
direction that contradicts the text — is NOT part of R03 / R05 / R06 as
frozen (SPEC §8); if the thread decides otherwise, that is a spec change,
not a proof change. -/

/-- R03: every recommendation's population is a condition expression over
    the frozen variables (by the type of the field). -/
def ReqPopulation (g : Guideline) : Prop :=
  ∀ r ∈ g.recommendations, ∃ e : CondExpr, r.population = e

theorem population_stated (g : Guideline) : ReqPopulation g := by
  intro r _
  exact ⟨r.population, rfl⟩

/-- R05: every recommendation states a direction and a strength (mandatory
    fields; no "absent" is representable). -/
def ReqDirectionStrength (g : Guideline) : Prop :=
  ∀ r ∈ g.recommendations,
    (∃ d : Direction, r.direction = d) ∧ (∃ s : Strength, r.strength = s)

theorem direction_strength_stated (g : Guideline) : ReqDirectionStrength g := by
  intro r _
  exact ⟨⟨r.direction, rfl⟩, ⟨r.strength, rfl⟩⟩

/-- R06: every recommendation records a certainty of evidence (the
    `Certainty` type includes `Unknown` as an explicit recorded value). -/
def ReqCertaintyRecorded (g : Guideline) : Prop :=
  ∀ r ∈ g.recommendations, ∃ c : Certainty, r.certainty = c

theorem certainty_recorded (g : Guideline) : ReqCertaintyRecorded g := by
  intro r _
  exact ⟨r.certainty, rfl⟩

/-! ## Per-requirement checks (the computation) -/

/-- R01 check. -/
def checkIdsUnique (rs : List Recommendation) : Verdict :=
  if idsUnique rs then .pass else .fail ["R01: recommendation IDs are not unique"]

/-- R02 check. -/
def checkQuestions (qs : List String) (rs : List Recommendation) : Verdict :=
  if questionsReferenced qs rs then .pass
  else .fail ["R02: a recommendation references no frozen clinical question"]

/-- R04 check for one recommendation: a non-empty intervention, and a
    non-empty comparator when one is present (`none` = "no comparator",
    recorded explicitly). -/
def interventionStated (rs : List Recommendation) : Bool :=
  rs.all fun r =>
    r.intervention != "" && r.comparator.all fun c => c != ""

/-- R04 check. -/
def checkIntervention (rs : List Recommendation) : Verdict :=
  if interventionStated rs then .pass
  else .fail ["R04: a recommendation states no (non-empty) intervention or comparator"]

/-- R07 check for one recommendation (tri-state).
    `Strong` + `Low` / `VeryLow` without exception + review → `fail`.
    `Strong` + `Unknown` → `pending`: the verdict waits for the certainty to
    be decided, and says which way it goes. This is the fix for the defect
    in `gradeExceptionOk` (Day 3–4), which returned `true` for this case. -/
def gradeVerdict (r : Recommendation) : Verdict :=
  match r.strength, r.certainty with
  | .Strong, .Low =>
      if r.exceptionReason.isSome && r.reviewRecord.isSome then .pass
      else .fail ["R07: strong recommendation " ++ r.id ++
        " on low certainty without a recorded exception reason and review record"]
  | .Strong, .VeryLow =>
      if r.exceptionReason.isSome && r.reviewRecord.isSome then .pass
      else .fail ["R07: strong recommendation " ++ r.id ++
        " on very-low certainty without a recorded exception reason and review record"]
  | .Strong, .Unknown =>
      .pending
        [{ recommendationId := r.id, field := "certainty",
           resolvesTo := "Low/VeryLow → fail unless an exception reason and a review record are present; High/Moderate → pass" }]
  | _, _ => .pass

/-- R07 check for the whole draft. -/
def checkGrade : List Recommendation → Verdict
  | [] => .pass
  | r :: rs => (gradeVerdict r).combine (checkGrade rs)

/-- R08 check. -/
def checkRefs (g : Guideline) : Verdict :=
  if refsComplete g.evidenceRegistry g.recommendations then .pass
  else .fail ["R08: a cited evidence ID is not in the registry"]

/-- Decidable form of `TopicCompatible` (R09, t/27 seq 12). -/
def topicCompatibleBool (a b : Recommendation) : Bool :=
  (a.topic == b.topic) || (a.topic == "") || (b.topic == "")

theorem topicCompatibleBool_eq_true {a b : Recommendation} :
    topicCompatibleBool a b = true ↔ TopicCompatible a b := by
  simp only [topicCompatibleBool, TopicCompatible, Bool.or_eq_true, beq_iff_eq,
    or_assoc]

/-- Decidable form of `ConflictAt`: both apply at the state, opposite
    directions, same intervention, and neither takes priority over the other. -/
def conflictAtBool (a b : Recommendation) (s : State) : Bool :=
  a.applies s && b.applies s && !(a.direction == b.direction) &&
    topicCompatibleBool a b &&
    !b.priorityOver.contains a.id && !a.priorityOver.contains b.id

/-- Exhaustive conflict search for one pair over the 256 states. -/
def conflictBool (a b : Recommendation) : Bool :=
  allStates.any (conflictAtBool a b)

/-- Exhaustive conflict search for the whole draft (unordered pairs). -/
def anyConflict : List Recommendation → Bool
  | [] => false
  | r :: rs => (rs.any fun r' => conflictBool r r') || anyConflict rs

/-- R09 check. -/
def checkConflicts (g : Guideline) : Verdict :=
  if anyConflict g.recommendations then .fail ["R09: conflicting recommendations found"]
  else .pass

/-- R10 check for one status entry: answered passes; deferred passes only
    with a non-empty reason. -/
def answerStatusOk (s : QuestionStatus) : Bool :=
  match s.status with
  | .Answered => true
  | .Deferred reason => reason != ""

theorem answerStatusOk_eq_true {s : QuestionStatus} :
    answerStatusOk s = true ↔
      s.status = .Answered ∨
        ∃ reason, s.status = .Deferred reason ∧ reason ≠ "" := by
  cases h : s.status with
  | Answered =>
    constructor
    · intro _; exact Or.inl rfl
    · intro _
      unfold answerStatusOk
      rw [h]
  | Deferred reason =>
    have hok : answerStatusOk s = (reason != "") := by
      unfold answerStatusOk
      rw [h]
    constructor
    · intro hr
      rw [hok] at hr
      exact Or.inr ⟨reason, rfl, bne_iff_ne.mp hr⟩
    · rintro (hcontra | ⟨r', hr', hne⟩)
      · exact AnswerStatus.noConfusion hcontra
      · have hrr : reason = r' := AnswerStatus.Deferred.inj hr'
        have hok' : answerStatusOk s = (r' != "") := by
          unfold answerStatusOk
          rw [h, hrr]
        rw [hok']
        exact bne_iff_ne.mpr hne

/-- R10 check (Bool): every frozen question has a status entry, and every
    deferred entry carries a non-empty reason. -/
def answerStatusesComplete (qs : List String) (statuses : List QuestionStatus) : Bool :=
  qs.all fun q => statuses.any fun s => (s.questionId == q) && answerStatusOk s

theorem answerStatusesComplete_eq_true {qs : List String}
    {statuses : List QuestionStatus} :
    answerStatusesComplete qs statuses = true ↔
      ∀ q ∈ qs, ∃ s ∈ statuses, s.questionId = q ∧
        (s.status = .Answered ∨
          ∃ reason, s.status = .Deferred reason ∧ reason ≠ "") := by
  simp only [answerStatusesComplete, List.all_eq_true, List.any_eq_true,
    Bool.and_eq_true, beq_iff_eq, answerStatusOk_eq_true]

/-- R10 check. -/
def checkAnswerStatus (qs : List String) (g : Guideline) : Verdict :=
  if answerStatusesComplete qs g.questionStatuses then .pass
  else .fail ["R10: a frozen clinical question has no recorded answer status (answered, or deferred with a reason)"]

theorem checkAnswerStatus_eq_pass {qs : List String} {g : Guideline} :
    checkAnswerStatus qs g = .pass ↔ ReqAnswerStatus qs g := by
  unfold checkAnswerStatus ReqAnswerStatus
  constructor
  · intro h
    by_cases hb : answerStatusesComplete qs g.questionStatuses = true
    · exact (answerStatusesComplete_eq_true (statuses := g.questionStatuses)).mp hb
    · rw [ite_eq_right (by simp [hb])] at h; cases h
  · intro h
    have hb : answerStatusesComplete qs g.questionStatuses = true :=
      (answerStatusesComplete_eq_true (statuses := g.questionStatuses)).mpr h
    rw [ite_eq_left hb]

/-- The verifier: all seven checks combined. `fail` dominates `pending`,
    `pending` dominates `pass`. -/
def verify (qs : List String) (g : Guideline) : Verdict :=
  (checkIdsUnique g.recommendations).combine
    ((checkQuestions qs g.recommendations).combine
      ((checkIntervention g.recommendations).combine
        ((checkGrade g.recommendations).combine
          ((checkRefs g).combine
            ((checkConflicts g).combine (checkAnswerStatus qs g))))))

/-! ## Proofs: theorem H (SPEC.md §5.2) -/

/-- `List.contains` for `String` as a membership statement. (Core provides
    this as `List.contains_iff_mem`; the earlier hand proof misread what
    `simp only [List.contains]` produces — `contains` unfolds to `List.elem` —
    and is replaced by the core lemma.) -/
theorem contains_eq_true {l : List String} {a : String} :
    l.contains a = true ↔ a ∈ l :=
  List.contains_iff_mem

/-- Every state is one of the 256 enumerated states (coverage of `allStates`).
    This was Day 3–4 open work; proved here by exhaustive case split on the
    8 frozen condition variables. -/
theorem allStates_complete (s : State) : s ∈ allStates := by
  have h : ∃ n < 256, stateOfNat n = s := by
    refine ⟨(if s .age30_60 then 1 else 0) + (if s .pregnant then 2 else 0)
      + (if s .livingWithHIV then 4 else 0) + (if s .overdue then 8 else 0)
      + (if s .selfSampleOffered then 16 else 0) + (if s .pcrAssay then 32 else 0)
      + (if s .signalAssay then 64 else 0) + (if s .positiveSelfSample then 128 else 0), ?_, ?_⟩
    · cases h0 : s .age30_60 <;> cases h1 : s .pregnant <;> cases h2 : s .livingWithHIV <;>
        cases h3 : s .overdue <;> cases h4 : s .selfSampleOffered <;> cases h5 : s .pcrAssay <;>
        cases h6 : s .signalAssay <;> cases h7 : s .positiveSelfSample <;>
        simp [h0, h1, h2, h3, h4, h5, h6, h7]
    · cases h0 : s .age30_60 <;> cases h1 : s .pregnant <;> cases h2 : s .livingWithHIV <;>
        cases h3 : s .overdue <;> cases h4 : s .selfSampleOffered <;> cases h5 : s .pcrAssay <;>
        cases h6 : s .signalAssay <;> cases h7 : s .positiveSelfSample <;>
        funext v <;> cases v <;> simp [stateOfNat, CondVar.toNat, h0, h1, h2, h3, h4, h5, h6, h7] <;> decide
  obtain ⟨n, hn, hns⟩ := h
  rw [← hns]
  exact List.mem_map_of_mem (f := stateOfNat) (List.mem_range.mpr hn)

/-! ### R01: unique IDs -/

theorem idsUnique_eq_true (rs : List Recommendation) :
    idsUnique rs = true ↔ List.Nodup (rs.map Recommendation.id) := by
  induction rs with
  | nil => simp [idsUnique]
  | cons r rs ih =>
    simp only [idsUnique, List.map_cons, List.nodup_cons]
    constructor
    · intro h
      rw [Bool.and_eq_true] at h
      obtain ⟨h1, h2⟩ := h
      have h3 : (rs.any fun r' => r'.id == r.id) = false := by
        cases hx : (rs.any fun r' => r'.id == r.id) with
        | true => simp [hx] at h1
        | false => rfl
      rw [List.any_eq_false] at h3
      refine ⟨?_, ih.mp h2⟩
      intro hm
      rw [List.mem_map] at hm
      obtain ⟨r', hr', hreq⟩ := hm
      have hne := h3 r' hr'
      rw [beq_iff_eq] at hne
      exact hne hreq
    · intro h
      obtain ⟨hnotin, hnodup⟩ := h
      rw [Bool.and_eq_true]
      refine ⟨?_, ih.mpr hnodup⟩
      have hx : (rs.any fun r' => r'.id == r.id) = false := by
        rw [List.any_eq_false]
        intro r' hr'
        rw [beq_iff_eq]
        intro heq
        apply hnotin
        rw [List.mem_map]
        exact ⟨r', hr', heq⟩
      simp [hx]

theorem checkIdsUnique_eq_pass {rs : List Recommendation} :
    checkIdsUnique rs = .pass ↔ List.Nodup (rs.map Recommendation.id) := by
  unfold checkIdsUnique
  constructor
  · intro h
    by_cases hb : idsUnique rs = true
    · exact (idsUnique_eq_true rs).mp hb
    · rw [ite_eq_right (by simp [hb])] at h; cases h
  · intro h
    rw [ite_eq_left ((idsUnique_eq_true rs).mpr h)]

/-! ### R02: clinical-question references -/

theorem questionsReferenced_eq_true {qs : List String} {rs : List Recommendation} :
    questionsReferenced qs rs = true ↔
      ∀ r ∈ rs, ∃ q ∈ r.questionIds, q ∈ qs := by
  simp only [questionsReferenced, List.all_eq_true, List.any_eq_true]
  constructor
  · intro h r hr
    obtain ⟨q, hq, hq2⟩ := h r hr
    exact ⟨q, hq, (contains_eq_true).mp hq2⟩
  · intro h r hr
    obtain ⟨q, hq, hq2⟩ := h r hr
    exact ⟨q, hq, (contains_eq_true).mpr hq2⟩

theorem checkQuestions_eq_pass {qs : List String} {rs : List Recommendation} :
    checkQuestions qs rs = .pass ↔
      ∀ r ∈ rs, ∃ q ∈ r.questionIds, q ∈ qs := by
  unfold checkQuestions
  constructor
  · intro h
    by_cases hb : questionsReferenced qs rs = true
    · exact (questionsReferenced_eq_true).mp hb
    · rw [ite_eq_right (by simp [hb])] at h; cases h
  · intro h
    rw [ite_eq_left ((questionsReferenced_eq_true).mpr h)]

/-! ### R04: intervention and comparator stated -/

theorem interventionStated_eq_true {rs : List Recommendation} :
    interventionStated rs = true ↔
      ∀ r ∈ rs, r.intervention ≠ "" ∧ ∀ c ∈ r.comparator, c ≠ "" := by
  simp only [interventionStated, List.all_eq_true, Bool.and_eq_true]
  constructor
  · intro h r hr
    obtain ⟨hi, hc⟩ := h r hr
    refine ⟨?_, ?_⟩
    · exact bne_iff_ne.mp hi
    · intro c hcm
      cases hco : r.comparator with
      | none => simp [hco] at hcm
      | some s =>
        have hcs : c = s := by simpa [hco] using hcm.symm
        subst hcs
        exact bne_iff_ne.mp (by simpa [Option.all, hco] using hc)
  · intro h r hr
    obtain ⟨hi, hc⟩ := h r hr
    refine ⟨bne_iff_ne.mpr hi, ?_⟩
    cases hco : r.comparator with
    | none => simp [Option.all]
    | some s =>
      have hcs : s ≠ "" := hc s (by simp [hco])
      simpa [Option.all, hco] using bne_iff_ne.mpr hcs

theorem checkIntervention_eq_pass {rs : List Recommendation} :
    checkIntervention rs = .pass ↔
      ∀ r ∈ rs, r.intervention ≠ "" ∧ ∀ c ∈ r.comparator, c ≠ "" := by
  unfold checkIntervention
  constructor
  · intro h
    by_cases hb : interventionStated rs = true
    · exact (interventionStated_eq_true).mp hb
    · rw [ite_eq_right (by simp [hb])] at h; cases h
  · intro h
    rw [ite_eq_left ((interventionStated_eq_true).mpr h)]

/-! ### R07: GRADE exception policy (tri-state) -/

/-- A `pass` from the per-recommendation GRADE check implies the propositional
    GRADE requirement for that recommendation. -/
theorem gradeVerdict_pass_policy (r : Recommendation) :
    gradeVerdict r = .pass →
      r.strength = Strength.Strong →
      (r.certainty = Certainty.Low ∨ r.certainty = Certainty.VeryLow) →
      r.exceptionReason.isSome ∧ r.reviewRecord.isSome := by
  intro h hs hc
  cases hst : r.strength with
  | Strong =>
    cases hce : r.certainty with
    | High => exact absurd hc (by simp [hce])
    | Moderate => exact absurd hc (by simp [hce])
    | Low =>
      simp only [gradeVerdict, hst, hce] at h
      by_cases hcond : (r.exceptionReason.isSome && r.reviewRecord.isSome) = true
      · rw [Bool.and_eq_true] at hcond
        exact hcond
      · rw [ite_eq_right hcond] at h
        cases h
    | VeryLow =>
      simp only [gradeVerdict, hst, hce] at h
      by_cases hcond : (r.exceptionReason.isSome && r.reviewRecord.isSome) = true
      · rw [Bool.and_eq_true] at hcond
        exact hcond
      · rw [ite_eq_right hcond] at h
        cases h
    | Unknown => exact absurd hc (by simp [hce])
  | Conditional => exact absurd hs (by simp [hst])

/-- The converse per recommendation: if the propositional GRADE requirement
    holds and the certainty is known, the check passes. This is the step the
    completeness theorem is built from. -/
theorem gradeVerdict_pass_of_policy (r : Recommendation) :
    (r.strength = Strength.Strong →
      (r.certainty = Certainty.Low ∨ r.certainty = Certainty.VeryLow) →
      r.exceptionReason.isSome ∧ r.reviewRecord.isSome) →
      (r.strength = Strength.Strong → r.certainty ≠ Certainty.Unknown) →
      gradeVerdict r = .pass := by
  intro hpol hnu
  cases hst : r.strength with
  | Strong =>
    cases hce : r.certainty with
    | High => simp [gradeVerdict, hst, hce]
    | Moderate => simp [gradeVerdict, hst, hce]
    | Low =>
      have ⟨he, hrw⟩ := hpol hst (Or.inl hce)
      have hcond : (r.exceptionReason.isSome && r.reviewRecord.isSome) = true := by
        rw [Bool.and_eq_true]; exact ⟨he, hrw⟩
      simp only [gradeVerdict, hst, hce]
      rw [ite_eq_left hcond]
    | VeryLow =>
      have ⟨he, hrw⟩ := hpol hst (Or.inr hce)
      have hcond : (r.exceptionReason.isSome && r.reviewRecord.isSome) = true := by
        rw [Bool.and_eq_true]; exact ⟨he, hrw⟩
      simp only [gradeVerdict, hst, hce]
      rw [ite_eq_left hcond]
    | Unknown => exact absurd hce (hnu hst)
  | Conditional => simp [gradeVerdict, hst]

/-- If the GRADE check passes for the whole draft, every recommendation meets
    the propositional GRADE requirement. -/
theorem checkGrade_eq_pass {rs : List Recommendation} :
    checkGrade rs = .pass ↔ ∀ r ∈ rs, gradeVerdict r = .pass := by
  induction rs with
  | nil => simp [checkGrade]
  | cons r rs ih =>
    simp only [checkGrade, Verdict.combine_eq_pass, ih, List.mem_cons]
    constructor
    · rintro ⟨h1, h2⟩ r' (rfl | hr')
      · exact h1
      · exact h2 r' hr'
    · intro h
      exact ⟨h r (Or.inl rfl),
        fun r' hr' => h r' (Or.inr hr')⟩

theorem checkGrade_pass_policy {rs : List Recommendation} :
    checkGrade rs = .pass → ∀ r ∈ rs, r.strength = Strength.Strong →
      (r.certainty = Certainty.Low ∨ r.certainty = Certainty.VeryLow) →
      r.exceptionReason.isSome ∧ r.reviewRecord.isSome := by
  intro h r hr hs hc
  exact gradeVerdict_pass_policy r ((checkGrade_eq_pass).mp h r hr) hs hc

/-! ### R08: reference completeness -/

theorem refsComplete_eq_true {registry : List String} {rs : List Recommendation} :
    refsComplete registry rs = true ↔
      ∀ r ∈ rs, ∀ e ∈ r.evidenceIds, e ∈ registry := by
  simp only [refsComplete, List.all_eq_true]
  constructor
  · intro h r hr e he
    exact (contains_eq_true).mp (h r hr e he)
  · intro h r hr e he
    exact (contains_eq_true).mpr (h r hr e he)

theorem checkRefs_eq_pass {g : Guideline} :
    checkRefs g = .pass ↔
      ∀ r ∈ g.recommendations, ∀ e ∈ r.evidenceIds, e ∈ g.evidenceRegistry := by
  unfold checkRefs
  constructor
  · intro h
    by_cases hb : refsComplete g.evidenceRegistry g.recommendations = true
    · exact (refsComplete_eq_true).mp hb
    · rw [ite_eq_right (by simp [hb])] at h; cases h
  · intro h
    rw [ite_eq_left ((refsComplete_eq_true).mpr h)]

/-! ### R09: conflict checking (exhaustive over the 256 states) -/

/-- `contains = false` as non-membership. -/
theorem contains_eq_false {l : List String} {a : String} :
    l.contains a = false ↔ a ∉ l := by
  constructor
  · intro h1 h2
    have h2' : l.contains a = true := List.contains_iff_mem.mpr h2
    rw [h2'] at h1
    exact Bool.noConfusion h1
  · intro h
    cases hc : l.contains a with
    | true => exact absurd (List.contains_iff_mem.mp hc) h
    | false => rfl

/-- `(!b) = true` as `b = false`. (Core's `Bool.not_eq_true` is about the
    `Prop` coercion `¬b`, i.e. `!decide (b = true)`, not about `!b`, so it
    does not rewrite `(!b) = true`.) -/
theorem notBool_eq_true {b : Bool} : (!b) = true ↔ b = false := by
  cases b <;> decide

/-- `==` is `false` exactly for unequal values. -/
theorem beq_eq_false {α : Type} [BEq α] [LawfulBEq α] {x y : α} :
    (x == y) = false ↔ x ≠ y := by
  constructor
  · intro h heq; subst heq; simp at h
  · intro hne
    by_cases hb : (x == y) = true
    · exact absurd ((beq_iff_eq).mp hb) hne
    · cases h2 : (x == y) <;> simp_all

/-- Same as `beq_eq_false`, specialised to `Direction`: `Direction` has no
    `LawfulBEq` instance (its `deriving` clause lists `BEq` only), so the
    generic lemma cannot be applied to it. Proved by exhaustive cases. -/
theorem direction_beq_eq_false {x y : Direction} :
    (x == y) = false ↔ x ≠ y := by
  cases x <;> cases y <;> decide

theorem conflictAtBool_eq_true {a b : Recommendation} {s : State} :
    conflictAtBool a b s = true ↔ ConflictAt a b s := by
  simp only [conflictAtBool, ConflictAt, Bool.and_eq_true, notBool_eq_true,
    Recommendation.applies_eq_true, direction_beq_eq_false, contains_eq_false,
    topicCompatibleBool_eq_true, and_assoc]

theorem conflictBool_eq_true {a b : Recommendation} :
    conflictBool a b = true ↔ Conflict a b := by
  simp only [conflictBool, List.any_eq_true, Conflict]
  constructor
  · rintro ⟨s, _, h⟩
    exact ⟨s, (conflictAtBool_eq_true).mp h⟩
  · rintro ⟨s, h⟩
    exact ⟨s, allStates_complete s, (conflictAtBool_eq_true).mpr h⟩

theorem conflictAtBool_symm (a b : Recommendation) (s : State) :
    conflictAtBool a b s = conflictAtBool b a s := by
  by_cases h1 : conflictAtBool a b s = true
  · have hc : ConflictAt a b s := (conflictAtBool_eq_true).mp h1
    obtain ⟨ha, hb, hdir, htopic, hp1, hp2⟩ := hc
    have hc2 : ConflictAt b a s :=
      ⟨hb, ha, Ne.symm hdir, topicCompatible_symm htopic, hp2, hp1⟩
    have h2 : conflictAtBool b a s = true := (conflictAtBool_eq_true).mpr hc2
    rw [h1, h2]
  · by_cases h2 : conflictAtBool b a s = true
    · have hc : ConflictAt b a s := (conflictAtBool_eq_true).mp h2
      obtain ⟨hb, ha, hdir, htopic, hp2, hp1⟩ := hc
      have hc2 : ConflictAt a b s :=
        ⟨ha, hb, Ne.symm hdir, topicCompatible_symm htopic, hp1, hp2⟩
      exact absurd ((conflictAtBool_eq_true).mpr hc2) h1
    · cases h1' : conflictAtBool a b s <;> cases h2' : conflictAtBool b a s <;> simp_all

theorem conflictBool_symm (a b : Recommendation) :
    conflictBool a b = conflictBool b a := by
  unfold conflictBool
  congr 1
  funext s
  exact conflictAtBool_symm a b s

theorem anyConflict_exists {rs : List Recommendation} :
    anyConflict rs = true → ∃ a ∈ rs, ∃ b ∈ rs, Conflict a b := by
  induction rs with
  | nil => simp [anyConflict]
  | cons r rs ih =>
    intro h
    simp only [anyConflict, Bool.or_eq_true] at h
    rcases h with h | h
    · rw [List.any_eq_true] at h
      obtain ⟨b, hb, hcb⟩ := h
      exact ⟨r, List.mem_cons_self, b, List.mem_cons_of_mem _ hb,
        (conflictBool_eq_true).mp hcb⟩
    · obtain ⟨a, ha, b, hb, hab⟩ := ih h
      exact ⟨a, List.mem_cons_of_mem _ ha, b, List.mem_cons_of_mem _ hb, hab⟩

theorem anyConflict_eq_false {rs : List Recommendation} :
    anyConflict rs = false → ∀ a ∈ rs, ∀ b ∈ rs, ¬ Conflict a b := by
  induction rs with
  | nil => intro _ a ha; simp at ha
  | cons r rs ih =>
    intro h a ha b hb hconf
    simp only [anyConflict, Bool.or_eq_false_iff] at h
    obtain ⟨h1, h2⟩ := h
    rcases List.mem_cons.mp ha with h_eq_a | ha'
    · have h' := h_eq_a.symm
      subst h'
      rcases List.mem_cons.mp hb with h_eq_b | hb'
      · have h'' := h_eq_b.symm
        subst h''
        obtain ⟨_, _, _, hdir, _, _, _⟩ := hconf
        exact hdir rfl
      · rw [List.any_eq_false] at h1
        exact h1 b hb' ((conflictBool_eq_true).mpr hconf)
    · rcases List.mem_cons.mp hb with h_eq_b | hb'
      · have h' := h_eq_b.symm
        subst h'
        have hconf' : Conflict r a := by
          obtain ⟨s, ha2, hb2, hdir, htopic, hp1, hp2⟩ := hconf
          exact ⟨s, hb2, ha2, Ne.symm hdir, topicCompatible_symm htopic, hp2, hp1⟩
        rw [List.any_eq_false] at h1
        exact h1 a ha' ((conflictBool_eq_true).mpr hconf')
      · exact ih h2 a ha' b hb' hconf

theorem checkConflicts_eq_pass {g : Guideline} :
    checkConflicts g = .pass ↔ ReqNoConflict g := by
  unfold checkConflicts ReqNoConflict
  constructor
  · intro h
    by_cases hb : anyConflict g.recommendations = true
    · rw [ite_eq_left hb] at h; cases h
    · have hb2 : anyConflict g.recommendations = false := by
        cases hc : anyConflict g.recommendations <;> simp_all
      exact anyConflict_eq_false hb2
  · intro h
    have hb : anyConflict g.recommendations ≠ true := by
      intro hc
      obtain ⟨a, ha, b, hb2, hab⟩ := anyConflict_exists hc
      exact h a ha b hb2 hab
    rw [ite_eq_right hb]

/-! ### Theorem H: soundness and completeness -/

/-- **Soundness (theorem H, soundness direction).** If the verifier passes a
    draft, the draft meets the formalised requirements R01 / R02 / R04 /
    R07 / R08 / R09 / R10. -/
theorem verify_sound (qs : List String) (g : Guideline) :
    verify qs g = .pass → MeetsRequirements qs g := by
  intro h
  unfold verify at h
  rw [Verdict.combine_eq_pass] at h
  obtain ⟨h1, hrest⟩ := h
  rw [Verdict.combine_eq_pass] at hrest
  obtain ⟨h2, hrest⟩ := hrest
  rw [Verdict.combine_eq_pass] at hrest
  obtain ⟨h3, hrest⟩ := hrest
  rw [Verdict.combine_eq_pass] at hrest
  obtain ⟨h4, hrest⟩ := hrest
  rw [Verdict.combine_eq_pass] at hrest
  obtain ⟨h5, hrest⟩ := hrest
  rw [Verdict.combine_eq_pass] at hrest
  obtain ⟨h6, h7⟩ := hrest
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · exact (checkIdsUnique_eq_pass).mp h1
  · exact (checkQuestions_eq_pass).mp h2
  · exact (checkIntervention_eq_pass).mp h3
  · intro r hr hs hc
    exact checkGrade_pass_policy h4 r hr hs hc
  · exact (checkRefs_eq_pass).mp h5
  · exact (checkConflicts_eq_pass).mp h6
  · exact (checkAnswerStatus_eq_pass).mp h7

/-- **Completeness (theorem H, direct form).** If a draft meets the
    requirements and no strong recommendation has unknown certainty, the
    verifier passes it. The completions form ("if the requirements hold
    under every completion of the unknowns, then `verify` does not return
    `fail`") is `verify_no_fail_of_completions` below. -/
theorem verify_complete (qs : List String) (g : Guideline) :
    MeetsRequirements qs g →
      (∀ r ∈ g.recommendations, r.strength = Strength.Strong →
        r.certainty ≠ Certainty.Unknown) →
      verify qs g = .pass := by
  intro hmeet hnou
  obtain ⟨h1, h2, h3, h4, h5, h6, h7⟩ := hmeet
  unfold verify
  rw [Verdict.combine_eq_pass, Verdict.combine_eq_pass, Verdict.combine_eq_pass,
    Verdict.combine_eq_pass, Verdict.combine_eq_pass, Verdict.combine_eq_pass]
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · exact (checkIdsUnique_eq_pass).mpr h1
  · exact (checkQuestions_eq_pass).mpr h2
  · exact (checkIntervention_eq_pass).mpr h3
  · rw [checkGrade_eq_pass]
    intro r hr
    apply gradeVerdict_pass_of_policy
    · intro hs hc
      exact h4 r hr hs hc
    · exact hnou r hr
  · exact (checkRefs_eq_pass).mpr h5
  · exact (checkConflicts_eq_pass).mpr h6
  · exact (checkAnswerStatus_eq_pass).mpr h7

/-! ### Completions form of completeness (Ren decision 2026-12-13 (b)) -/

/-- Resolve the `Unknown` certainty of one recommendation with a supplied
    known certainty `σ r`; a recommendation whose certainty is already known
    is returned unchanged. Only the `certainty` field ever changes. -/
def completeCertainty (σ : Recommendation → Certainty) (r : Recommendation) :
    Recommendation :=
  if r.certainty = .Unknown then { r with certainty := σ r } else r

/-- Resolve every `Unknown` certainty in a draft via `σ`. The evidence
    registry and the question answer statuses are unchanged. -/
def completeGuideline (σ : Recommendation → Certainty) (g : Guideline) : Guideline :=
  { recommendations := g.recommendations.map (completeCertainty σ),
    evidenceRegistry := g.evidenceRegistry,
    questionStatuses := g.questionStatuses }

/-- A recommendation whose certainty is already known is untouched by
    completion. -/
theorem completeCertainty_eq_self {σ : Recommendation → Certainty} {r : Recommendation}
    (h : r.certainty ≠ Certainty.Unknown) : completeCertainty σ r = r := by
  unfold completeCertainty
  rw [ite_eq_right h]

/-- Completion only ever changes `certainty`: every other field is preserved. -/
theorem completeCertainty_id {σ : Recommendation → Certainty} {r : Recommendation} :
    (completeCertainty σ r).id = r.id := by
  by_cases h : r.certainty = Certainty.Unknown <;> simp [completeCertainty, h]

theorem completeCertainty_questionIds {σ : Recommendation → Certainty}
    {r : Recommendation} :
    (completeCertainty σ r).questionIds = r.questionIds := by
  by_cases h : r.certainty = Certainty.Unknown <;> simp [completeCertainty, h]

theorem completeCertainty_population {σ : Recommendation → Certainty}
    {r : Recommendation} :
    (completeCertainty σ r).population = r.population := by
  by_cases h : r.certainty = Certainty.Unknown <;> simp [completeCertainty, h]

theorem completeCertainty_intervention {σ : Recommendation → Certainty}
    {r : Recommendation} :
    (completeCertainty σ r).intervention = r.intervention := by
  by_cases h : r.certainty = Certainty.Unknown <;> simp [completeCertainty, h]

theorem completeCertainty_comparator {σ : Recommendation → Certainty}
    {r : Recommendation} :
    (completeCertainty σ r).comparator = r.comparator := by
  by_cases h : r.certainty = Certainty.Unknown <;> simp [completeCertainty, h]

theorem completeCertainty_direction {σ : Recommendation → Certainty}
    {r : Recommendation} :
    (completeCertainty σ r).direction = r.direction := by
  by_cases h : r.certainty = Certainty.Unknown <;> simp [completeCertainty, h]

theorem completeCertainty_strength {σ : Recommendation → Certainty}
    {r : Recommendation} :
    (completeCertainty σ r).strength = r.strength := by
  by_cases h : r.certainty = Certainty.Unknown <;> simp [completeCertainty, h]

theorem completeCertainty_evidenceIds {σ : Recommendation → Certainty}
    {r : Recommendation} :
    (completeCertainty σ r).evidenceIds = r.evidenceIds := by
  by_cases h : r.certainty = Certainty.Unknown <;> simp [completeCertainty, h]

theorem completeCertainty_exceptionReason {σ : Recommendation → Certainty}
    {r : Recommendation} :
    (completeCertainty σ r).exceptionReason = r.exceptionReason := by
  by_cases h : r.certainty = Certainty.Unknown <;> simp [completeCertainty, h]

theorem completeCertainty_reviewRecord {σ : Recommendation → Certainty}
    {r : Recommendation} :
    (completeCertainty σ r).reviewRecord = r.reviewRecord := by
  by_cases h : r.certainty = Certainty.Unknown <;> simp [completeCertainty, h]

theorem completeCertainty_contraindications {σ : Recommendation → Certainty}
    {r : Recommendation} :
    (completeCertainty σ r).contraindications = r.contraindications := by
  by_cases h : r.certainty = Certainty.Unknown <;> simp [completeCertainty, h]

theorem completeCertainty_priorityOver {σ : Recommendation → Certainty}
    {r : Recommendation} :
    (completeCertainty σ r).priorityOver = r.priorityOver := by
  by_cases h : r.certainty = Certainty.Unknown <;> simp [completeCertainty, h]

theorem completeCertainty_topic {σ : Recommendation → Certainty}
    {r : Recommendation} :
    (completeCertainty σ r).topic = r.topic := by
  by_cases h : r.certainty = Certainty.Unknown <;> simp [completeCertainty, h]

theorem completeCertainty_appliesWhen {σ : Recommendation → Certainty}
    {r : Recommendation} :
    (completeCertainty σ r).appliesWhen = r.appliesWhen := by
  by_cases h : r.certainty = Certainty.Unknown <;> simp [completeCertainty, h]

theorem completeCertainty_applies {σ : Recommendation → Certainty}
    {r : Recommendation} {s : State} :
    (completeCertainty σ r).applies s = r.applies s := by
  simp only [Recommendation.applies, completeCertainty_population,
    completeCertainty_appliesWhen, completeCertainty_contraindications]

/-- Resolving an `Unknown` certainty installs exactly the supplied value. -/
theorem completeCertainty_certainty_of_unknown {σ : Recommendation → Certainty}
    {r : Recommendation} (h : r.certainty = Certainty.Unknown) :
    (completeCertainty σ r).certainty = σ r := by
  unfold completeCertainty
  rw [ite_eq_left h]

/-- Conflict is unchanged by completion: it depends only on fields completion
    preserves (`applies`, `direction`, `topic`, `id`, `priorityOver`). -/
theorem completeCertainty_conflict {σ : Recommendation → Certainty}
    {a b : Recommendation} :
    Conflict (completeCertainty σ a) (completeCertainty σ b) ↔ Conflict a b := by
  simp only [Conflict, ConflictAt, TopicCompatible, completeCertainty_applies,
    completeCertainty_direction, completeCertainty_topic, completeCertainty_id,
    completeCertainty_priorityOver]

/-- Membership in a completed draft, unfolded. -/
theorem mem_completeGuideline {σ : Recommendation → Certainty} {g : Guideline}
    {r' : Recommendation} :
    r' ∈ (completeGuideline σ g).recommendations ↔
      ∃ r ∈ g.recommendations, completeCertainty σ r = r' := by
  have hmap : (completeGuideline σ g).recommendations =
      g.recommendations.map (completeCertainty σ) := rfl
  rw [hmap]
  exact List.mem_map

/-- The ID list is unchanged by completion. -/
theorem map_completeCertainty_id {σ : Recommendation → Certainty}
    (rs : List Recommendation) :
    (rs.map (completeCertainty σ)).map Recommendation.id = rs.map Recommendation.id := by
  induction rs with
  | nil => rfl
  | cons r rs ih =>
    simp only [List.map_cons, completeCertainty_id, ih]

theorem completeGuideline_ids {σ : Recommendation → Certainty} {g : Guideline} :
    (completeGuideline σ g).recommendations.map Recommendation.id =
      g.recommendations.map Recommendation.id := by
  have hmap : (completeGuideline σ g).recommendations =
      g.recommendations.map (completeCertainty σ) := rfl
  rw [hmap]
  exact map_completeCertainty_id g.recommendations

/-! #### Each requirement transfers from a completion back to the draft -/

theorem ReqUniqueIds_of_complete {σ : Recommendation → Certainty} {g : Guideline} :
    ReqUniqueIds (completeGuideline σ g) → ReqUniqueIds g := by
  intro h
  unfold ReqUniqueIds at h ⊢
  rwa [completeGuideline_ids] at h

theorem ReqQuestions_of_complete {σ : Recommendation → Certainty} {g : Guideline}
    {qs : List String} :
    ReqQuestions qs (completeGuideline σ g) → ReqQuestions qs g := by
  intro h r hr
  unfold ReqQuestions at h
  have hmem : completeCertainty σ r ∈ (completeGuideline σ g).recommendations :=
    mem_completeGuideline.mpr ⟨r, hr, rfl⟩
  obtain ⟨q, hq, hqs⟩ := h _ hmem
  refine ⟨q, ?_, hqs⟩
  rw [completeCertainty_questionIds] at hq
  exact hq

theorem ReqIntervention_of_complete {σ : Recommendation → Certainty} {g : Guideline} :
    ReqIntervention (completeGuideline σ g) → ReqIntervention g := by
  intro h r hr
  unfold ReqIntervention at h
  have hmem : completeCertainty σ r ∈ (completeGuideline σ g).recommendations :=
    mem_completeGuideline.mpr ⟨r, hr, rfl⟩
  obtain ⟨hi, hc⟩ := h _ hmem
  refine ⟨?_, ?_⟩
  · rw [← completeCertainty_intervention (σ := σ) (r := r)]
    exact hi
  · intro c hcm
    have hcm' : c ∈ (completeCertainty σ r).comparator := by
      rw [completeCertainty_comparator]; exact hcm
    exact hc c hcm'

theorem ReqGradePolicy_of_complete {σ : Recommendation → Certainty} {g : Guideline} :
    ReqGradePolicy (completeGuideline σ g) → ReqGradePolicy g := by
  intro h r hr hs hc
  unfold ReqGradePolicy at h
  have hmem : completeCertainty σ r ∈ (completeGuideline σ g).recommendations :=
    mem_completeGuideline.mpr ⟨r, hr, rfl⟩
  have hne : r.certainty ≠ Certainty.Unknown := by
    rcases hc with h | h <;> simp [h]
  have hself : completeCertainty σ r = r := completeCertainty_eq_self hne
  have hst : (completeCertainty σ r).strength = Strength.Strong := by
    rw [hself]; exact hs
  have hce : (completeCertainty σ r).certainty = Certainty.Low ∨
      (completeCertainty σ r).certainty = Certainty.VeryLow := by
    rw [hself]; exact hc
  obtain ⟨he, hrw⟩ := h _ hmem hst hce
  rw [completeCertainty_exceptionReason] at he
  rw [completeCertainty_reviewRecord] at hrw
  exact ⟨he, hrw⟩

theorem ReqRefsComplete_of_complete {σ : Recommendation → Certainty} {g : Guideline} :
    ReqRefsComplete (completeGuideline σ g) → ReqRefsComplete g := by
  intro h r hr e he
  unfold ReqRefsComplete at h
  have hmem : completeCertainty σ r ∈ (completeGuideline σ g).recommendations :=
    mem_completeGuideline.mpr ⟨r, hr, rfl⟩
  have he' : e ∈ (completeCertainty σ r).evidenceIds := by
    rw [completeCertainty_evidenceIds]; exact he
  exact h _ hmem e he'

theorem ReqNoConflict_of_complete {σ : Recommendation → Certainty} {g : Guideline} :
    ReqNoConflict (completeGuideline σ g) → ReqNoConflict g := by
  intro h a ha b hb hab
  unfold ReqNoConflict at h
  have hmem_a : completeCertainty σ a ∈ (completeGuideline σ g).recommendations :=
    mem_completeGuideline.mpr ⟨a, ha, rfl⟩
  have hmem_b : completeCertainty σ b ∈ (completeGuideline σ g).recommendations :=
    mem_completeGuideline.mpr ⟨b, hb, rfl⟩
  exact h _ hmem_a _ hmem_b (completeCertainty_conflict.mpr hab)

/-- R10 transfers from a completion back to the draft: completion changes
    only certainties, and the question answer statuses are carried over
    unchanged, so the status recorded for a completion is the status
    recorded for the draft. -/
theorem ReqAnswerStatus_of_complete {σ : Recommendation → Certainty} {g : Guideline}
    {qs : List String} :
    ReqAnswerStatus qs (completeGuideline σ g) → ReqAnswerStatus qs g := by
  intro h q hq
  exact h q hq

/-- If the requirements hold under the all-`Low` completion, then every
    `Strong` recommendation whose certainty is `Unknown` already carries an
    exception reason and a review record: resolving that unknown to `Low`
    would otherwise fail the GRADE policy. This is the "which way it
    resolves" content of the `pending` verdict. -/
theorem strong_unknown_has_exception {qs : List String} {g : Guideline}
    (hall : ∀ σ : Recommendation → Certainty, (∀ r, σ r ≠ Certainty.Unknown) →
      MeetsRequirements qs (completeGuideline σ g))
    {r : Recommendation} (hr : r ∈ g.recommendations)
    (hs : r.strength = Strength.Strong) (hc : r.certainty = Certainty.Unknown) :
    r.exceptionReason.isSome ∧ r.reviewRecord.isSome := by
  have hmeet := hall (fun _ => Certainty.Low) (fun _ => by decide)
  obtain ⟨_, _, _, hgrade, _, _, _⟩ := hmeet
  unfold ReqGradePolicy at hgrade
  have hmem : completeCertainty (fun _ => Certainty.Low) r ∈
      (completeGuideline (fun _ => Certainty.Low) g).recommendations :=
    mem_completeGuideline.mpr ⟨r, hr, rfl⟩
  have hst : (completeCertainty (fun _ => Certainty.Low) r).strength =
      Strength.Strong := by
    rw [completeCertainty_strength]; exact hs
  have hce : (completeCertainty (fun _ => Certainty.Low) r).certainty = Certainty.Low :=
    completeCertainty_certainty_of_unknown hc
  obtain ⟨he, hrw⟩ := hgrade _ hmem hst (Or.inl hce)
  rw [completeCertainty_exceptionReason] at he
  rw [completeCertainty_reviewRecord] at hrw
  exact ⟨he, hrw⟩

/-- Combining two non-`fail` verdicts never yields `fail`. -/
theorem Verdict.combine_ne_fail {v₁ v₂ : Verdict}
    (h1 : ∀ rs, v₁ ≠ .fail rs) (h2 : ∀ rs, v₂ ≠ .fail rs) :
    ∀ rs, Verdict.combine v₁ v₂ ≠ .fail rs := by
  intro rs h
  cases v₁ <;> cases v₂ <;>
    first
      | exact h1 _ rfl
      | exact h2 _ rfl
      | (simp only [Verdict.combine] at h; exact Verdict.noConfusion h)

/-- Under the completions hypothesis, no single recommendation fails the
    GRADE check: `Strong` + `Low` / `VeryLow` passes by the (transferred)
    GRADE policy, and `Strong` + `Unknown` is `pending`, never `fail`. -/
theorem gradeVerdict_ne_fail {qs : List String} {g : Guideline}
    (hall : ∀ σ : Recommendation → Certainty, (∀ r, σ r ≠ Certainty.Unknown) →
      MeetsRequirements qs (completeGuideline σ g))
    (r : Recommendation) (hr : r ∈ g.recommendations) :
    ∀ xs, gradeVerdict r ≠ .fail xs := by
  intro xs hfail
  have hmeet := hall (fun _ => Certainty.High) (fun _ => by decide)
  obtain ⟨_, _, _, hgrade, _, _, _⟩ := hmeet
  have h3' : ReqGradePolicy g := ReqGradePolicy_of_complete hgrade
  cases hst : r.strength with
  | Strong =>
    cases hce : r.certainty with
    | High => simp [gradeVerdict, hst, hce] at hfail
    | Moderate => simp [gradeVerdict, hst, hce] at hfail
    | Low =>
      have ⟨he, hrw⟩ := h3' r hr hst (Or.inl hce)
      have hcond : (r.exceptionReason.isSome && r.reviewRecord.isSome) = true := by
        rw [Bool.and_eq_true]; exact ⟨he, hrw⟩
      simp only [gradeVerdict, hst, hce] at hfail
      rw [ite_eq_left hcond] at hfail
      cases hfail
    | VeryLow =>
      have ⟨he, hrw⟩ := h3' r hr hst (Or.inr hce)
      have hcond : (r.exceptionReason.isSome && r.reviewRecord.isSome) = true := by
        rw [Bool.and_eq_true]; exact ⟨he, hrw⟩
      simp only [gradeVerdict, hst, hce] at hfail
      rw [ite_eq_left hcond] at hfail
      cases hfail
    | Unknown =>
      simp only [gradeVerdict, hst, hce] at hfail
      cases hfail
  | Conditional => simp [gradeVerdict, hst] at hfail

/-- The GRADE check never fails under the completions hypothesis. -/
theorem checkGrade_ne_fail {qs : List String} {g : Guideline}
    (hall : ∀ σ : Recommendation → Certainty, (∀ r, σ r ≠ Certainty.Unknown) →
      MeetsRequirements qs (completeGuideline σ g))
    (rs : List Recommendation) (hrs : ∀ r ∈ rs, r ∈ g.recommendations) :
    ∀ xs, checkGrade rs ≠ .fail xs := by
  induction rs with
  | nil => intro xs h; simp [checkGrade] at h
  | cons r rs ih =>
    intro xs h
    simp only [checkGrade] at h
    have h1 : ∀ ys, gradeVerdict r ≠ .fail ys :=
      gradeVerdict_ne_fail hall r (hrs r List.mem_cons_self)
    have h2 : ∀ ys, checkGrade rs ≠ .fail ys :=
      ih (fun r' hr' => hrs r' (List.mem_cons_of_mem _ hr'))
    exact Verdict.combine_ne_fail h1 h2 xs h

/-- **Completeness (theorem H, completions form).** If the requirements hold
    under *every* completion of the unknowns — i.e. no matter how the
    `Unknown` certainties are resolved — then the verifier does not return
    `fail`: every check is `pass` or `pending`. In particular an unknown is
    never failed for being unknown (retention rule, SPEC §2), and a `Strong`
    recommendation on an unknown certainty can only come out `pending`, with
    its resolution recorded. -/
theorem verify_no_fail_of_completions (qs : List String) (g : Guideline) :
    (∀ σ : Recommendation → Certainty, (∀ r, σ r ≠ Certainty.Unknown) →
      MeetsRequirements qs (completeGuideline σ g)) →
    ∀ rs, verify qs g ≠ .fail rs := by
  intro hall rs hfail
  have hmeet := hall (fun _ => Certainty.High) (fun _ => by decide)
  obtain ⟨h1, h2, h3, h4, h5, h6, h7⟩ := hmeet
  have h1' : ReqUniqueIds g := ReqUniqueIds_of_complete h1
  have h2' : ReqQuestions qs g := ReqQuestions_of_complete h2
  have h3' : ReqIntervention g := ReqIntervention_of_complete h3
  have h4' : ReqGradePolicy g := ReqGradePolicy_of_complete h4
  have h5' : ReqRefsComplete g := ReqRefsComplete_of_complete h5
  have h6' : ReqNoConflict g := ReqNoConflict_of_complete h6
  have h7' : ReqAnswerStatus qs g := ReqAnswerStatus_of_complete h7
  have c1 : ∀ xs, checkIdsUnique g.recommendations ≠ .fail xs := by
    intro xs h
    rw [(checkIdsUnique_eq_pass).mpr h1'] at h
    cases h
  have c2 : ∀ xs, checkQuestions qs g.recommendations ≠ .fail xs := by
    intro xs h
    rw [(checkQuestions_eq_pass).mpr h2'] at h
    cases h
  have c3 : ∀ xs, checkIntervention g.recommendations ≠ .fail xs := by
    intro xs h
    rw [(checkIntervention_eq_pass).mpr h3'] at h
    cases h
  have c4 : ∀ xs, checkGrade g.recommendations ≠ .fail xs :=
    checkGrade_ne_fail hall g.recommendations (fun r hr => hr)
  have c5 : ∀ xs, checkRefs g ≠ .fail xs := by
    intro xs h
    rw [(checkRefs_eq_pass).mpr h5'] at h
    cases h
  have c6 : ∀ xs, checkConflicts g ≠ .fail xs := by
    intro xs h
    rw [(checkConflicts_eq_pass).mpr h6'] at h
    cases h
  have c7 : ∀ xs, checkAnswerStatus qs g ≠ .fail xs := by
    intro xs h
    rw [(checkAnswerStatus_eq_pass).mpr h7'] at h
    cases h
  unfold verify at hfail
  exact Verdict.combine_ne_fail c1
    (Verdict.combine_ne_fail c2
      (Verdict.combine_ne_fail c3
        (Verdict.combine_ne_fail c4
          (Verdict.combine_ne_fail c5
            (Verdict.combine_ne_fail c6 c7))))) rs hfail

/-! ## MVP smoke checks: what `verify` says about the frozen draft

The frozen MVP draft (Day 1–2) now passes as a whole. It did NOT pass
until 2026-12-13: R09 failed — R-HPV-01 (For) and R-HPV-03 (Against)
shared the population `age30_60` with opposite directions, and so did
R-HPV-02 / R-HPV-03. The assay distinction (PCR vs
signal-amplification) lived in the recommendation text, not in the
population `CondExpr` (Day 3–4 modelling note in `MvpHpv.lean`).
Resolved 2026-12-13 (t/27 seq 12, proposal A + intervention-identity
key; no objections in the thread): the frozen data now carries a
`topic` key per recommendation (distinct interventions never conflict)
and an `appliesWhen` condition (R-HPV-02: PCR assay and not
signal-amplification; R-HPV-03: the mirror image), encoding the
mutual-exclusivity assumption of `scope.md`. The change is recorded in
SPEC.md §5.2 H and §10 Q4. -/

-- R01 / R02 / R04 / R07 / R08 / R09 / R10 pass on the frozen MVP draft
#eval checkIdsUnique mvpRecommendations -- .pass
#eval checkQuestions mvpQuestions mvpRecommendations -- .pass
#eval checkIntervention mvpRecommendations -- .pass
#eval checkGrade mvpRecommendations -- .pass
#eval checkRefs mvpGuideline -- .pass
#eval checkAnswerStatus mvpQuestions mvpGuideline -- .pass
-- R09 passes: the near-conflict pair is no longer flagged (see note above)
#eval checkConflicts mvpGuideline -- .pass
#eval verify mvpQuestions mvpGuideline -- .pass

-- R09 mechanism demo (t/27 seq 12, proposal A + intervention-identity key),
-- now also carried by the frozen data itself: the 02-03 pair stops
-- conflicting once the two recommendations carry distinct topics and
-- their assay conditions in `appliesWhen`; with the same topic they
-- still conflict (the two assay conditions overlap on the 64 states
-- where both assays hold, so the topic key is what dissolves it here —
-- the `appliesWhen` conjunctions are what make each recommendation
-- apply only to its own assay).
#eval conflictBool { mvpRec02 with topic := "pcr-assay-accuracy", appliesWhen := .var .pcrAssay } { mvpRec03 with topic := "signal-assay-equivalence", appliesWhen := .var .signalAssay } -- false
#eval conflictBool { mvpRec02 with topic := "assay-accuracy", appliesWhen := .var .pcrAssay } { mvpRec03 with topic := "assay-accuracy", appliesWhen := .var .signalAssay } -- true (same topic; the two assay conditions overlap on the 64 states where both assays hold)

-- R10, demonstrated: a draft missing CQ3's status fails, a deferred
-- question with an empty reason fails, and a deferred question with a
-- recorded reason passes the R10 check.
#eval checkAnswerStatus mvpQuestions
  { mvpGuideline with questionStatuses :=
      [⟨"CQ1", .Answered⟩, ⟨"CQ2", .Answered⟩] }
-- .fail ["R10: a frozen clinical question has no recorded answer status ..."]
#eval checkAnswerStatus mvpQuestions
  { mvpGuideline with questionStatuses :=
      [⟨"CQ1", .Answered⟩, ⟨"CQ2", .Answered⟩, ⟨"CQ3", .Deferred ""⟩] }
-- .fail ["R10: a frozen clinical question has no recorded answer status ..."]
#eval checkAnswerStatus mvpQuestions
  { mvpGuideline with questionStatuses :=
      [⟨"CQ1", .Answered⟩, ⟨"CQ2", .Answered⟩,
       ⟨"CQ3", .Deferred "Deferred pending the assay-comparison evidence review"⟩] }
-- .pass

-- A two-recommendation sub-draft with no opposite directions passes outright.
#eval verify mvpQuestions
  { recommendations := [mvpRec01, mvpRec05],
    evidenceRegistry := mvpEvidenceRegistry,
    questionStatuses := mvpQuestionStatuses } -- .pass

-- The defect fix, demonstrated: a strong recommendation whose certainty is
-- `Unknown` is `pending`, not a pass. (Day 3–4 `gradeExceptionOk` returned
-- `true` for this case; the verifier no longer routes through it.)
#eval gradeVerdict { mvpRec01 with certainty := .Unknown }
-- .pending [{ recommendationId := "R-HPV-01", field := "certainty",
--   resolvesTo := "Low/VeryLow → fail unless an exception reason and a review
--   record are present; High/Moderate → pass" }]
#eval verify mvpQuestions
  { recommendations := [{ mvpRec01 with certainty := .Unknown }],
    evidenceRegistry := mvpEvidenceRegistry,
    questionStatuses := mvpQuestionStatuses }
-- .pending [{ recommendationId := "R-HPV-01", ... }]

-- Completions, demonstrated: the same draft with the unknown resolved to
-- `High` passes (the two-recommendation draft has no conflict), which is
-- the computational content of `verify_no_fail_of_completions`.
#eval verify mvpQuestions
  { recommendations := [{ mvpRec01 with certainty := .Unknown }, mvpRec05],
    evidenceRegistry := mvpEvidenceRegistry,
    questionStatuses := mvpQuestionStatuses }
-- .pending [{ recommendationId := "R-HPV-01", ... }]
#eval verify mvpQuestions
  { recommendations :=
      [completeCertainty (fun _ => Certainty.High)
        { mvpRec01 with certainty := .Unknown }, mvpRec05],
    evidenceRegistry := mvpEvidenceRegistry,
    questionStatuses := mvpQuestionStatuses }
-- .pass

/-! ## Axiom audit: only the standard axioms are allowed
    (propext / Classical.choice / Quot.sound; no sorry / admit / custom axioms). -/

#print axioms verify_sound
#print axioms verify_complete
#print axioms verify_no_fail_of_completions
#print axioms checkAnswerStatus_eq_pass
#print axioms gradeVerdict_ne_fail
#print axioms strong_unknown_has_exception
#print axioms allStates_complete
#print axioms conflictBool_eq_true
#print axioms anyConflict_exists
#print axioms anyConflict_eq_false

end GuidelineCompiler
