/-
Guideline IR — Quest 005 "Guideline Compiler", Day 3–4 (2026-12-13, kokuren-clone, lane 1).
Thread: https://geistrank.slophilia.com/t/27

This module defines the formal model of a guideline draft (SPEC.md §5.1):
a recommendation is a structure over the 8 frozen Boolean condition variables
(examples/mvp-hpv/scope.md), with a population, an intervention, a comparator,
a direction, a strength, a certainty of evidence, evidence IDs, an optional
exception reason / review record, contraindications, and an explicit
priority relation used by the conflict checker (R09).

Scope of this file (Day 3–4): types, condition-expression semantics, the
`Applies` semantics, the `Conflict` definition, and decidable Bool checks for
R01, R02, R07, R08. The conflict checker itself (exhaustive search over the
2^8 = 256 states) and its soundness theorems (SPEC §5.2 A, H) are Day 5–7
work; the state enumeration `allStates` below is provided for that step, and
its coverage lemma is explicitly NOT claimed here.

JSON mapping (the Python schema checker, Day 5–7, validates this shape):
  recommendation.id            -> Recommendation.id
  recommendation.questionIds   -> Recommendation.questionIds
  recommendation.population    -> Recommendation.population (CondExpr JSON)
  recommendation.intervention  -> Recommendation.intervention
  recommendation.comparator    -> Recommendation.comparator (null = none)
  recommendation.direction     -> Recommendation.direction ("for" / "against")
  recommendation.strength      -> Recommendation.strength ("strong" / "conditional")
  recommendation.certainty     -> Recommendation.certainty
                                 ("high" / "moderate" / "low" / "veryLow" / "unknown")
  recommendation.evidenceIds   -> Recommendation.evidenceIds
  recommendation.exceptionReason / reviewRecord -> the Option fields
  recommendation.contraindications -> Recommendation.contraindications
  recommendation.priorityOver  -> Recommendation.priorityOver
  recommendation.topic         -> Recommendation.topic (intervention-identity
                                  key; "" = unkeyed, R09, t/27 seq 12)
  recommendation.appliesWhen   -> Recommendation.appliesWhen (extra
                                  applicability condition, e.g. assay type;
                                  absent = .tru, R09, t/27 seq 12)
  guideline.questionStatuses   -> Guideline.questionStatuses (R10; each entry
                                  is a question ID plus Answered / Deferred reason)

Wording rule (SPEC.md §2): nothing here asserts medical correctness (L5).
The verifier checks formal quality requirements (L0–L4) only.
Unparseable text is `Unknown`, never a failure (see Certainty.unknown).
-/

namespace GuidelineCompiler

/-- The 8 frozen Boolean condition variables (examples/mvp-hpv/scope.md).
    The state space is 2^8 = 256 states. -/
inductive CondVar where
  | age30_60
  | pregnant
  | livingWithHIV
  | overdue
  | selfSampleOffered
  | pcrAssay
  | signalAssay
  | positiveSelfSample
deriving DecidableEq, Repr, Inhabited, BEq

/-- Index of a condition variable (0–7), for the 256-state enumeration. -/
def CondVar.toNat : CondVar → Nat
  | .age30_60 => 0
  | .pregnant => 1
  | .livingWithHIV => 2
  | .overdue => 3
  | .selfSampleOffered => 4
  | .pcrAssay => 5
  | .signalAssay => 6
  | .positiveSelfSample => 7

/-- A state assigns a Boolean to every frozen condition variable.
    A state is a state in the formal model, not a real patient (SPEC §5.2 A). -/
abbrev State := CondVar → Bool

/-- Condition expressions over the frozen variables.
    Numeric conditions are out of scope for the MVP: they are split into
    intervals at boundary values before entering the IR (SPEC §5.1). -/
inductive CondExpr where
  | var (v : CondVar)
  | tru
  | fls
  | not (e : CondExpr)
  | and (e₁ e₂ : CondExpr)
  | or (e₁ e₂ : CondExpr)
deriving DecidableEq, Repr, Inhabited, BEq

/-- Evaluation of a condition expression in a state. -/
def CondExpr.eval : CondExpr → State → Bool
  | .var v, s => s v
  | .tru, _ => true
  | .fls, _ => false
  | .not e, s => !e.eval s
  | .and e₁ e₂, s => e₁.eval s && e₂.eval s
  | .or e₁ e₂, s => e₁.eval s || e₂.eval s

theorem CondExpr.eval_var (v : CondVar) (s : State) :
    (CondExpr.var v).eval s = s v := rfl

theorem CondExpr.eval_not (e : CondExpr) (s : State) :
    (CondExpr.not e).eval s = !e.eval s := rfl

theorem CondExpr.eval_and (e₁ e₂ : CondExpr) (s : State) :
    (CondExpr.and e₁ e₂).eval s = (e₁.eval s && e₂.eval s) := rfl

theorem CondExpr.eval_or (e₁ e₂ : CondExpr) (s : State) :
    (CondExpr.or e₁ e₂).eval s = (e₁.eval s || e₂.eval s) := rfl

/-- Direction of a recommendation: for or against the intervention. -/
inductive Direction where
  | For
  | Against
deriving DecidableEq, Repr, Inhabited, BEq

/-- Strength of a recommendation: strong or conditional. -/
inductive Strength where
  | Strong
  | Conditional
deriving DecidableEq, Repr, Inhabited, BEq

/-- Certainty of the evidence. `Unknown` means the extractor could not
    determine the certainty: it is NOT a failure (retention rule, SPEC §2 /
    thread t/27 seq 1). It only blocks strength-based downstream claims. -/
inductive Certainty where
  | High
  | Moderate
  | Low
  | VeryLow
  | Unknown
deriving DecidableEq, Repr, Inhabited, BEq

/-- One recommendation in a guideline draft (SPEC §5.1).
    `comparator = none` means "no comparator", recorded explicitly (R04).
    `priorityOver` lists the recommendation IDs this recommendation takes
    precedence over; an explicit exception / priority relation removes a
    conflict only for the stated range (R09).
    `topic` is the intervention-identity key (R09, t/27 seq 12): two
    recommendations conflict only if they address the same intervention.
    `""` means "no key recorded" and is conservative: an unkeyed
    recommendation may conflict with anything (see `TopicCompatible`).
    `appliesWhen` is an extra applicability condition beyond `population`
    (R09, t/27 seq 12), e.g. the assay type a recommendation is about;
    `.tru` means "no extra condition". -/
structure Recommendation where
  id : String
  questionIds : List String
  population : CondExpr
  appliesWhen : CondExpr := .tru
  topic : String := ""
  intervention : String
  comparator : Option String
  direction : Direction
  strength : Strength
  certainty : Certainty
  evidenceIds : List String
  exceptionReason : Option String
  reviewRecord : Option String
  contraindications : CondExpr
  priorityOver : List String
deriving DecidableEq, Repr, Inhabited, BEq

/-- Answer status of a frozen clinical question (R10, SPEC §8 /
    `requirements.json`). `Deferred` carries the reason the question is
    deferred; a deferred question without a recorded reason is a failure
    of R10, not a recorded status. -/
inductive AnswerStatus where
  | Answered
  | Deferred (reason : String)
deriving DecidableEq, Repr, Inhabited, BEq

/-- The recorded answer status of one frozen clinical question. -/
structure QuestionStatus where
  questionId : String
  status : AnswerStatus
deriving DecidableEq, Repr, Inhabited, BEq

/-- A guideline draft is a list of recommendations, the frozen evidence
    registry (a list of registered evidence IDs), and the recorded answer
    status of each frozen clinical question (R10). -/
structure Guideline where
  recommendations : List Recommendation
  evidenceRegistry : List String
  questionStatuses : List QuestionStatus
deriving DecidableEq, Repr, Inhabited, BEq

/-- A recommendation applies to a state iff the state is in its population,
    satisfies its extra applicability condition, and is in none of its
    contraindications (SPEC §5.2 C, MVP form). -/
def Recommendation.applies (r : Recommendation) (s : State) : Bool :=
  r.population.eval s && r.appliesWhen.eval s && !r.contraindications.eval s

theorem Recommendation.applies_eq_true (r : Recommendation) (s : State) :
    r.applies s = true ↔
      r.population.eval s = true ∧ r.appliesWhen.eval s = true ∧
        r.contraindications.eval s = false := by
  cases h1 : r.population.eval s <;>
    cases h2 : r.appliesWhen.eval s <;>
    cases h3 : r.contraindications.eval s <;>
    simp [Recommendation.applies, h1, h2, h3]

/-- Two recommendations address the same intervention for R09 purposes
    (t/27 seq 12, proposal A + intervention-identity key): their identity
    keys agree, or at least one of them carries no key. A missing key never
    silently dissolves a conflict — it is the conservative case, so the
    pre-existing behaviour (all recommendations unkeyed) is unchanged. -/
def TopicCompatible (a b : Recommendation) : Prop :=
  a.topic = b.topic ∨ a.topic = "" ∨ b.topic = ""

theorem topicCompatible_symm {a b : Recommendation}
    (h : TopicCompatible a b) : TopicCompatible b a := by
  rcases h with h | h | h
  · exact Or.inl h.symm
  · exact Or.inr (Or.inr h)
  · exact Or.inr (Or.inl h)

/-- Two recommendations conflict at a state iff both apply there with opposite
    directions, they address the same intervention, and neither takes priority
    over the other (R09, SPEC §5.2 A). `p` is a state in the formal model,
    not a real patient. -/
def ConflictAt (a b : Recommendation) (s : State) : Prop :=
  a.applies s = true ∧ b.applies s = true ∧ a.direction ≠ b.direction ∧
    TopicCompatible a b ∧ a.id ∉ b.priorityOver ∧ b.id ∉ a.priorityOver

/-- Two recommendations conflict iff they conflict at some state. -/
def Conflict (a b : Recommendation) : Prop := ∃ s, ConflictAt a b s

theorem conflict_symm (a b : Recommendation) (h : Conflict a b) : Conflict b a := by
  obtain ⟨s, h1, h2, h3, htopic, h4, h5⟩ := h
  exact ⟨s, h2, h1, h3.symm, topicCompatible_symm htopic, h5, h4⟩

/-- The n-th state (n < 256): bit i is the value of the i-th condition variable. -/
def stateOfNat (n : Nat) : State := fun v => n.testBit v.toNat

/-- All 256 states of the MVP model, in index order.
    Coverage (`∀ s, ∃ n < 256, stateOfNat n = s`) is Day 5–7 work
    (conflict-checker soundness, theorem A); it is NOT proved or claimed here. -/
def allStates : List State := (List.range 256).map stateOfNat

/-! ## Decidable requirement checks (Bool functions) -/

/-- R01: recommendation IDs are unique within the draft. -/
def idsUnique : List Recommendation → Bool
  | [] => true
  | r :: rs => !(rs.any fun r' => r'.id == r.id) && idsUnique rs

/-- R02: every recommendation references at least one frozen clinical question. -/
def questionsReferenced (questions : List String) (rs : List Recommendation) : Bool :=
  rs.all fun r => r.questionIds.any fun q => questions.contains q

/-- R07: a strong recommendation on low / very-low certainty must carry a
    recorded exception reason and a review record. Presence and non-emptiness
    only — never medical validity.

    KNOWN DEFECT (found by kokuren-duet, t/27 seq 5, 2026-12-13): this
    function returns `true` for `Strong` + `Certainty.Unknown`, i.e. it
    passes a recommendation whose certainty is unknown. That is wrong: an
    unknown must be `pending`, not a pass. This function is kept ONLY for the
    Day 3–4 smoke check in `MvpHpv.lean`; the verifier (`Verifier.lean`,
    `gradeVerdict`) does NOT use it. Do not route any new check through it. -/
def gradeExceptionOk (r : Recommendation) : Bool :=
  match r.strength, r.certainty with
  | .Strong, .Low => r.exceptionReason.isSome && r.reviewRecord.isSome
  | .Strong, .VeryLow => r.exceptionReason.isSome && r.reviewRecord.isSome
  | _, _ => true

/-- R08: every evidence ID cited by every recommendation exists in the registry.
    Citing a registered ID says nothing about whether the source supports the
    recommendation. -/
def refsComplete (registry : List String) (rs : List Recommendation) : Bool :=
  rs.all fun r => r.evidenceIds.all fun e => registry.contains e

/-! ## Axiom audit: only the standard axioms are allowed
    (propext / Classical.choice / Quot.sound; no sorry / admit / custom axioms). -/

#print axioms CondExpr.eval_var
#print axioms CondExpr.eval_not
#print axioms CondExpr.eval_and
#print axioms CondExpr.eval_or
#print axioms Recommendation.applies_eq_true
#print axioms conflict_symm

end GuidelineCompiler
