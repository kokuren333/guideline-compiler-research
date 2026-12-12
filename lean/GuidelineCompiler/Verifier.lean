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
    completion of the unknowns, then `verify` does not return `fail`.

Scope: the four frozen checks R01 / R02 / R07 / R08 plus the exhaustive
conflict check R09 over the 256 states (SPEC §5.2 A). R03–R06 / R10 are
Day 5–7 follow-ups and are NOT part of `MeetsRequirements` yet; the spec is
not weakened by this — the restriction is recorded here and in SPEC.md §5.2.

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

/-- What it means for a guideline draft to meet the (currently formalised)
    quality requirements: R01 / R02 / R07 / R08 / R09. R03–R06 / R10 are not
    formalised yet and are not claimed here. -/
def MeetsRequirements (qs : List String) (g : Guideline) : Prop :=
  ReqUniqueIds g ∧ ReqQuestions qs g ∧ ReqGradePolicy g ∧
    ReqRefsComplete g ∧ ReqNoConflict g

/-! ## Per-requirement checks (the computation) -/

/-- R01 check. -/
def checkIdsUnique (rs : List Recommendation) : Verdict :=
  if idsUnique rs then .pass else .fail ["R01: recommendation IDs are not unique"]

/-- R02 check. -/
def checkQuestions (qs : List String) (rs : List Recommendation) : Verdict :=
  if questionsReferenced qs rs then .pass
  else .fail ["R02: a recommendation references no frozen clinical question"]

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

/-- Decidable form of `ConflictAt`: both apply at the state, opposite
    directions, and neither takes priority over the other. -/
def conflictAtBool (a b : Recommendation) (s : State) : Bool :=
  a.applies s && b.applies s && !(a.direction == b.direction) &&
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

/-- The verifier: all five checks combined. `fail` dominates `pending`,
    `pending` dominates `pass`. -/
def verify (qs : List String) (g : Guideline) : Verdict :=
  (checkIdsUnique g.recommendations).combine
    ((checkQuestions qs g.recommendations).combine
      ((checkGrade g.recommendations).combine
        ((checkRefs g).combine (checkConflicts g))))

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
    · rw [if_neg (by simp [hb])] at h; cases h
  · intro h
    rw [if_pos ((idsUnique_eq_true rs).mpr h)]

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
    · rw [if_neg (by simp [hb])] at h; cases h
  · intro h
    rw [if_pos ((questionsReferenced_eq_true).mpr h)]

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
      · rw [if_neg hcond] at h
        cases h
    | VeryLow =>
      simp only [gradeVerdict, hst, hce] at h
      by_cases hcond : (r.exceptionReason.isSome && r.reviewRecord.isSome) = true
      · rw [Bool.and_eq_true] at hcond
        exact hcond
      · rw [if_neg hcond] at h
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
      rw [if_pos hcond]
    | VeryLow =>
      have ⟨he, hrw⟩ := hpol hst (Or.inr hce)
      have hcond : (r.exceptionReason.isSome && r.reviewRecord.isSome) = true := by
        rw [Bool.and_eq_true]; exact ⟨he, hrw⟩
      simp only [gradeVerdict, hst, hce]
      rw [if_pos hcond]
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
    · rw [if_neg (by simp [hb])] at h; cases h
  · intro h
    rw [if_pos ((refsComplete_eq_true).mpr h)]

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
    Recommendation.applies_eq_true, direction_beq_eq_false, contains_eq_false, and_assoc]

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
    obtain ⟨ha, hb, hdir, hp1, hp2⟩ := hc
    have hc2 : ConflictAt b a s := ⟨hb, ha, Ne.symm hdir, hp2, hp1⟩
    have h2 : conflictAtBool b a s = true := (conflictAtBool_eq_true).mpr hc2
    rw [h1, h2]
  · by_cases h2 : conflictAtBool b a s = true
    · have hc : ConflictAt b a s := (conflictAtBool_eq_true).mp h2
      obtain ⟨hb, ha, hdir, hp2, hp1⟩ := hc
      have hc2 : ConflictAt a b s := ⟨ha, hb, Ne.symm hdir, hp1, hp2⟩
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
        obtain ⟨_, _, _, hdir, _, _⟩ := hconf
        exact hdir rfl
      · rw [List.any_eq_false] at h1
        exact h1 b hb' ((conflictBool_eq_true).mpr hconf)
    · rcases List.mem_cons.mp hb with h_eq_b | hb'
      · have h' := h_eq_b.symm
        subst h'
        have hconf' : Conflict r a := by
          obtain ⟨s, ha2, hb2, hdir, hp1, hp2⟩ := hconf
          exact ⟨s, hb2, ha2, Ne.symm hdir, hp2, hp1⟩
        rw [List.any_eq_false] at h1
        exact h1 a ha' ((conflictBool_eq_true).mpr hconf')
      · exact ih h2 a ha' b hb' hconf

theorem checkConflicts_eq_pass {g : Guideline} :
    checkConflicts g = .pass ↔ ReqNoConflict g := by
  unfold checkConflicts ReqNoConflict
  constructor
  · intro h
    by_cases hb : anyConflict g.recommendations = true
    · rw [if_pos hb] at h; cases h
    · have hb2 : anyConflict g.recommendations = false := by
        cases hc : anyConflict g.recommendations <;> simp_all
      exact anyConflict_eq_false hb2
  · intro h
    have hb : anyConflict g.recommendations ≠ true := by
      intro hc
      obtain ⟨a, ha, b, hb2, hab⟩ := anyConflict_exists hc
      exact h a ha b hb2 hab
    rw [if_neg hb]

/-! ### Theorem H: soundness and completeness -/

/-- **Soundness (theorem H, soundness direction).** If the verifier passes a
    draft, the draft meets the formalised requirements R01 / R02 / R07 /
    R08 / R09. -/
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
  obtain ⟨h4, h5⟩ := hrest
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · exact (checkIdsUnique_eq_pass).mp h1
  · exact (checkQuestions_eq_pass).mp h2
  · intro r hr hs hc
    exact checkGrade_pass_policy h3 r hr hs hc
  · exact (checkRefs_eq_pass).mp h4
  · exact (checkConflicts_eq_pass).mp h5

/-- **Completeness (theorem H, direct form).** If a draft meets the
    requirements and no strong recommendation has unknown certainty, the
    verifier passes it. The full completions form ("if the requirements hold
    under every completion of the unknowns, then `verify` does not return
    `fail`") is the next slice; it is NOT claimed here. -/
theorem verify_complete (qs : List String) (g : Guideline) :
    MeetsRequirements qs g →
      (∀ r ∈ g.recommendations, r.strength = Strength.Strong →
        r.certainty ≠ Certainty.Unknown) →
      verify qs g = .pass := by
  intro hmeet hnou
  obtain ⟨h1, h2, h3, h4, h5⟩ := hmeet
  unfold verify
  rw [Verdict.combine_eq_pass, Verdict.combine_eq_pass, Verdict.combine_eq_pass,
    Verdict.combine_eq_pass]
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · exact (checkIdsUnique_eq_pass).mpr h1
  · exact (checkQuestions_eq_pass).mpr h2
  · rw [checkGrade_eq_pass]
    intro r hr
    apply gradeVerdict_pass_of_policy
    · intro hs hc
      exact h3 r hr hs hc
    · exact hnou r hr
  · exact (checkRefs_eq_pass).mpr h4
  · exact (checkConflicts_eq_pass).mpr h5

/-! ## MVP smoke checks: what `verify` says about the frozen draft

The frozen MVP draft (Day 1–2) does NOT pass as a whole, and that is the
checker working as specified, not a bug in it: R01 / R02 / R07 / R08 pass,
but R09 fails — R-HPV-01 (For) and R-HPV-03 (Against) share the population
`age30_60` with opposite directions, and so do R-HPV-02 / R-HPV-03. The
assay distinction (PCR vs signal-amplification) lives in the recommendation
text, not in the population `CondExpr` (Day 3–4 modelling note in
`MvpHpv.lean`). The fix is a modelling decision for the Quest 005 thread —
encode the assay condition in the population, or add an explicit priority /
exception relation — NOT a silent change to the frozen data. The frozen data
is left untouched here. -/

-- R01 / R02 / R07 / R08 pass on the frozen MVP draft
#eval checkIdsUnique mvpRecommendations -- .pass
#eval checkQuestions mvpQuestions mvpRecommendations -- .pass
#eval checkGrade mvpRecommendations -- .pass
#eval checkRefs mvpGuideline -- .pass
-- R09 fails: the near-conflict pair is flagged (see note above)
#eval checkConflicts mvpGuideline -- .fail ["R09: conflicting recommendations found"]
#eval verify mvpQuestions mvpGuideline -- .fail ["R09: conflicting recommendations found"]

-- A two-recommendation sub-draft with no opposite directions passes outright.
#eval verify mvpQuestions
  { recommendations := [mvpRec01, mvpRec05],
    evidenceRegistry := mvpEvidenceRegistry } -- .pass

-- The defect fix, demonstrated: a strong recommendation whose certainty is
-- `Unknown` is `pending`, not a pass. (Day 3–4 `gradeExceptionOk` returned
-- `true` for this case; the verifier no longer routes through it.)
#eval gradeVerdict { mvpRec01 with certainty := .Unknown }
-- .pending [{ recommendationId := "R-HPV-01", field := "certainty",
--   resolvesTo := "Low/VeryLow → fail unless an exception reason and a review
--   record are present; High/Moderate → pass" }]
#eval verify mvpQuestions
  { recommendations := [{ mvpRec01 with certainty := .Unknown }],
    evidenceRegistry := mvpEvidenceRegistry }
-- .pending [{ recommendationId := "R-HPV-01", ... }]

/-! ## Axiom audit: only the standard axioms are allowed
    (propext / Classical.choice / Quot.sound; no sorry / admit / custom axioms). -/

#print axioms verify_sound
#print axioms verify_complete
#print axioms allStates_complete
#print axioms conflictBool_eq_true
#print axioms anyConflict_exists
#print axioms anyConflict_eq_false

end GuidelineCompiler
