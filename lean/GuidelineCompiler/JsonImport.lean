/-
JSON importer: extractor output -> Lean `Guideline` — Quest 005, Day 8–9 (005-E).
Thread: https://geistrank.slophilia.com/t/27

This module closes the extractor -> verifier loop: the rule-based extractor
(`extractor/cpg_extract.py`) emits IR JSON (shape pinned in
`extractor/INPUT_FORMAT.md` and `lean/GuidelineCompiler/GuidelineIR.lean`);
this module parses that JSON back into the `Guideline` type so the Lean
verifier (`Verifier.lean`) can check extractor output directly.

Retention rule (SPEC.md §2): nothing is silently dropped.
- `Certainty` strings the importer does not recognise become
  `Certainty.Unknown` and are recorded in the `unknown` list.
- The extractor's own top-level `unknown` list (`{recommendation, field,
  reason}` entries) is carried through into the result, so records the
  extractor already made (unregistered evidence IDs, unknown clinical
  questions, unparseable condition expressions) are preserved.
- Values the IR cannot represent are structural errors, not silent drops:
  a `direction` / `strength` of `"unknown"`, and a condition expression of
  `{"unknown": ...}`, make `parseRecommendation` / `parseGuideline` fail
  with a message naming the recommendation and field. The extractor has
  already recorded those in its `unknown` list; inventing a value here
  would hide them.

The evidence registry and the clinical-question answer statuses are NOT
part of the extractor output: they come from the frozen sources
(`MvpHpv.mvpEvidenceRegistry`, `MvpHpv.mvpQuestionStatuses`) and are passed
in as arguments, so each versioned input stays separately versioned
(AGENTS.md: version draft, policy, evidence data and checker separately).

Total, deterministic, no `sorry` / `admit` / custom axioms. Condition
expressions recurse on an explicit fuel bound (max depth 64) instead of a
`partial def`, so the axiom audit stays clean.
-/

import Lean.Data.Json
import GuidelineCompiler.GuidelineIR

namespace GuidelineCompiler

/-- Maximum nesting depth of a condition expression in JSON. The frozen MVP
    drafts nest at most 2 deep; 64 leaves ample room while keeping the
    parser total. -/
def maxCondExprDepth : Nat := 64

/-- One field the extractor or the importer could not parse, kept as a
    record instead of being dropped (retention rule, SPEC.md §2). -/
structure UnknownField where
  recId : String
  field : String
  reason : String
deriving DecidableEq, Repr, Inhabited, BEq

/-- Result of importing one extractor JSON document: the guideline plus
    every unknown field recorded on the way (extractor's own list included). -/
structure ImportResult where
  guideline : Guideline
  unknown : List UnknownField
deriving DecidableEq, Repr, Inhabited, BEq

/-! ## Field access helpers -/

/-- Required string field; missing key or non-string value is an error. -/
def getStrField (j : Lean.Json) (k : String) : Except String String := do
  let v ← j.getObjVal? k
  v.getStr?

/-- Required array field; missing key or non-array value is an error. -/
def getArrField (j : Lean.Json) (k : String) : Except String (Array Lean.Json) := do
  let v ← j.getObjVal? k
  v.getArr?

/-- Required object field; missing key or non-object value is an error. -/
def getObjField (j : Lean.Json) (k : String) : Except String Lean.Json := do
  j.getObjVal? k

/-- Required list-of-strings field. -/
def getStrListField (j : Lean.Json) (k : String) : Except String (List String) := do
  let arr ← getArrField j k
  arr.toList.mapM fun v => v.getStr?

/-- Optional string field: JSON `null` or a missing key is `none`; a
    non-string, non-null value is an error. -/
def getOptStrField (j : Lean.Json) (k : String) : Except String (Option String) := do
  match j.getObjVal? k with
  | .error _ => pure none
  | .ok .null => pure none
  | .ok (.str s) => pure (some s)
  | .ok _ => .error s!"field {k} must be a string or null"

/-! ## Enum parsers -/

/-- The 8 frozen condition variables (examples/mvp-hpv/scope.md). An
    unknown name is a structural error: the IR has no way to represent it,
    and the extractor has already recorded it in its `unknown` list. -/
def parseCondVar (s : String) : Except String CondVar :=
  match s with
  | "age30_60" => .ok .age30_60
  | "pregnant" => .ok .pregnant
  | "livingWithHIV" => .ok .livingWithHIV
  | "overdue" => .ok .overdue
  | "selfSampleOffered" => .ok .selfSampleOffered
  | "pcrAssay" => .ok .pcrAssay
  | "signalAssay" => .ok .signalAssay
  | "positiveSelfSample" => .ok .positiveSelfSample
  | _ => .error s!"unknown condition variable: {s}"

/-- Condition expression from its JSON encoding (INPUT_FORMAT.md):
    `{"var": name}`, `{"tru": true}`, `{"fls": true}`,
    `{"not": e}`, `{"and": [e, e]}`, `{"or": [e, e]}`.
    `{"unknown": reason}` is a structural error: the extractor could not
    parse the expression, and the IR must not invent one. -/
def parseCondExpr : Nat → Lean.Json → Except String CondExpr
  | 0, _ => .error "condition expression nesting too deep (limit 64)"
  | n + 1, j => do
    if let .ok v := j.getObjVal? "var" then
      let s ← v.getStr?
      let cv ← parseCondVar s
      return .var cv
    else if let .ok b := j.getObjVal? "tru" then
      let t ← b.getBool?
      if t then return .tru else .error "{\"tru\" must be true}"
    else if let .ok b := j.getObjVal? "fls" then
      let t ← b.getBool?
      if t then return .fls else .error "{\"fls\" must be true}"
    else if let .ok e := j.getObjVal? "not" then
      let e' ← parseCondExpr n e
      return .not e'
    else if let .ok a := j.getObjVal? "and" then
      let arr ← a.getArr?
      if arr.size != 2 then
        .error "{\"and\" expects exactly 2 operands}"
      else
        let e₁ ← parseCondExpr n arr[0]!
        let e₂ ← parseCondExpr n arr[1]!
        return .and e₁ e₂
    else if let .ok o := j.getObjVal? "or" then
      let arr ← o.getArr?
      if arr.size != 2 then
        .error "{\"or\" expects exactly 2 operands}"
      else
        let e₁ ← parseCondExpr n arr[0]!
        let e₂ ← parseCondExpr n arr[1]!
        return .or e₁ e₂
    else if let .ok r := j.getObjVal? "unknown" then
      let msg ← r.getStr?
      .error s!"unparseable condition expression recorded by extractor: {msg}"
    else
      .error "unrecognized condition expression (expected var/tru/fls/not/and/or)"

/-- Direction from `"for"` / `"against"`. `"unknown"` is an error: the IR
    has no Unknown direction, and inventing one would hide the extractor's
    record. -/
def parseDirection (s : String) : Except String Direction :=
  match s with
  | "for" => .ok .For
  | "against" => .ok .Against
  | _ => .error s!"unknown direction: {s}"

/-- Strength from `"strong"` / `"conditional"`. `"unknown"` is an error,
    for the same reason as `parseDirection`. -/
def parseStrength (s : String) : Except String Strength :=
  match s with
  | "strong" => .ok .Strong
  | "conditional" => .ok .Conditional
  | _ => .error s!"unknown strength: {s}"

/-- Certainty from its JSON string. The second component reports whether
    the string was unrecognised: then the value is `Certainty.Unknown`
    (retention rule) and the caller records an `UnknownField`. The literal
    `"unknown"` is a known Unknown, not an unrecognised string. -/
def parseCertainty (s : String) : Certainty × Bool :=
  match s with
  | "high" => (.High, false)
  | "moderate" => (.Moderate, false)
  | "low" => (.Low, false)
  | "veryLow" | "very-low" | "very low" => (.VeryLow, false)
  | "unknown" => (.Unknown, false)
  | _ => (.Unknown, true)

/-! ## Recommendation and guideline parsers -/

/-- Optional condition-expression field: a missing key or JSON `null` is
    `.tru` (no extra condition, R09 `appliesWhen` default); a present value
    is parsed like any other condition expression. -/
def getOptCondExprField (j : Lean.Json) (k : String) : Except String CondExpr := do
  match j.getObjVal? k with
  | .error _ => pure .tru
  | .ok .null => pure .tru
  | .ok v => parseCondExpr maxCondExprDepth v

/-- One recommendation record from its JSON object. Returns the
    recommendation plus any unknown fields recorded while parsing it
    (currently: unrecognised certainty strings). -/
def parseRecommendation (j : Lean.Json) :
    Except String (Recommendation × List UnknownField) := do
  let id ← getStrField j "id"
  let questionIds ← getStrListField j "questionIds"
  let population ← parseCondExpr maxCondExprDepth (← getObjField j "population")
  let intervention ← getStrField j "intervention"
  let comparator ← getOptStrField j "comparator"
  let direction ← parseDirection (← getStrField j "direction")
  let strength ← parseStrength (← getStrField j "strength")
  let certStr ← getStrField j "certainty"
  let (certainty, certUnknown) := parseCertainty certStr
  let evidenceIds ← getStrListField j "evidenceIds"
  let exceptionReason ← getOptStrField j "exceptionReason"
  let reviewRecord ← getOptStrField j "reviewRecord"
  let contraindications ←
    parseCondExpr maxCondExprDepth (← getObjField j "contraindications")
  let priorityOver ← getStrListField j "priorityOver"
  -- R09 (t/27 seq 12): optional fields, defaulting to the unkeyed /
  -- unrestricted values so extractor v0 output (which omits them) still
  -- imports, and the round-trip against the frozen MVP data is preserved.
  let topic := (← getOptStrField j "topic").getD ""
  let appliesWhen ← getOptCondExprField j "appliesWhen"
  let unknowns :=
    if certUnknown then
      [{ recId := id, field := "certainty",
         reason := s!"unrecognized certainty value: {certStr}" }]
    else []
  return ({ id := id
            questionIds := questionIds
            population := population
            appliesWhen := appliesWhen
            topic := topic
            intervention := intervention
            comparator := comparator
            direction := direction
            strength := strength
            certainty := certainty
            evidenceIds := evidenceIds
            exceptionReason := exceptionReason
            reviewRecord := reviewRecord
            contraindications := contraindications
            priorityOver := priorityOver }, unknowns)

/-- One entry of the extractor's top-level `unknown` list:
    `{recommendation, field, reason}`. -/
def parseUnknownField (j : Lean.Json) : Except String UnknownField := do
  let recId ← getStrField j "recommendation"
  let field ← getStrField j "field"
  let reason ← getStrField j "reason"
  return { recId := recId, field := field, reason := reason }

/-- A whole extractor JSON document into a `Guideline`. The evidence
    registry and the question answer statuses come from the frozen sources
    (passed in), not from the extractor output. The result's `unknown` list
    is the extractor's own list plus any fields the importer itself could
    not parse (unrecognised certainty strings). -/
def parseGuideline (registry : List String) (statuses : List QuestionStatus)
    (j : Lean.Json) : Except String ImportResult := do
  let recsJson ← getArrField j "recommendations"
  let parsed ← recsJson.toList.mapM parseRecommendation
  let recs := parsed.map Prod.fst
  let ownUnknowns := parsed.flatMap Prod.snd
  let extractorUnknowns ←
    match j.getObjVal? "unknown" with
    | .error _ => pure []
    | .ok u => do
      let arr ← u.getArr?
      arr.toList.mapM parseUnknownField
  return { guideline := { recommendations := recs
                          evidenceRegistry := registry
                          questionStatuses := statuses }
           unknown := extractorUnknowns ++ ownUnknowns }

/-! ## Smoke checks (expected outputs in comments) -/

-- A minimal recommendation parses, with no unknowns recorded.
#eval match Lean.Json.parse
    "{\"id\": \"R-T-01\", \"questionIds\": [\"CQ1\"], \"population\": {\"var\": \"age30_60\"}, \"intervention\": \"Offer self-sampling\", \"comparator\": null, \"direction\": \"for\", \"strength\": \"strong\", \"certainty\": \"moderate\", \"evidenceIds\": [\"E01\"], \"exceptionReason\": null, \"reviewRecord\": null, \"contraindications\": {\"fls\": true}, \"priorityOver\": []}" with
  | .error e => s!"json error: {e}"
  | .ok j => match parseRecommendation j with
    | .error e => s!"import error: {e}"
    | .ok (r, u) => s!"ok id={r.id} certainty={repr r.certainty} unknowns={u.length}"
-- ok id=R-T-01 certainty=Certainty.Moderate unknowns=0

-- An unrecognised certainty string becomes Unknown and is recorded.
#eval match Lean.Json.parse
    "{\"id\": \"R-T-02\", \"questionIds\": [\"CQ1\"], \"population\": {\"var\": \"age30_60\"}, \"intervention\": \"x\", \"comparator\": null, \"direction\": \"for\", \"strength\": \"conditional\", \"certainty\": \"maybe\", \"evidenceIds\": [], \"exceptionReason\": null, \"reviewRecord\": null, \"contraindications\": {\"fls\": true}, \"priorityOver\": []}" with
  | .error e => s!"json error: {e}"
  | .ok j => match parseRecommendation j with
    | .error e => s!"import error: {e}"
    | .ok (r, u) => s!"ok certainty={repr r.certainty} unknowns={u.length} field={(u.head?.map UnknownField.field)}"
-- ok certainty=Certainty.Unknown unknowns=1 field=some "certainty"

-- A condition expression the extractor could not parse is a structural error.
#eval match Lean.Json.parse
    "{\"id\": \"R-T-03\", \"questionIds\": [\"CQ1\"], \"population\": {\"unknown\": \"unknown condition variable 'age99'\"}, \"intervention\": \"x\", \"comparator\": null, \"direction\": \"for\", \"strength\": \"conditional\", \"certainty\": \"low\", \"evidenceIds\": [], \"exceptionReason\": null, \"reviewRecord\": null, \"contraindications\": {\"fls\": true}, \"priorityOver\": []}" with
  | .error e => s!"json error: {e}"
  | .ok j => match parseRecommendation j with
    | .error e => s!"import error: {e}"
    | .ok _ => "unexpectedly ok"
-- import error: unparseable condition expression recorded by extractor: unknown condition variable 'age99'

-- Nested condition expressions parse (and / not).
#eval match Lean.Json.parse
    "{\"and\": [{\"var\": \"age30_60\"}, {\"not\": {\"var\": \"pregnant\"}}]}" with
  | .error e => s!"json error: {e}"
  | .ok j => match parseCondExpr maxCondExprDepth j with
    | .error e => s!"import error: {e}"
    | .ok e => s!"ok {repr e}"
-- ok CondExpr.and (CondExpr.var CondVar.age30_60) (CondExpr.not (CondExpr.var CondVar.pregnant))

-- A recommendation with R09 fields parses them; topic and appliesWhen
-- are carried into the record.
#eval match Lean.Json.parse
    "{\"id\": \"R-T-04\", \"questionIds\": [\"CQ1\"], \"population\": {\"var\": \"age30_60\"}, \"intervention\": \"x\", \"comparator\": null, \"direction\": \"for\", \"strength\": \"conditional\", \"certainty\": \"low\", \"evidenceIds\": [], \"exceptionReason\": null, \"reviewRecord\": null, \"contraindications\": {\"fls\": true}, \"priorityOver\": [], \"topic\": \"pcr-assay-accuracy\", \"appliesWhen\": {\"var\": \"pcrAssay\"}}" with
  | .error e => s!"json error: {e}"
  | .ok j => match parseRecommendation j with
    | .error e => s!"import error: {e}"
    | .ok (r, u) => s!"ok topic={r.topic} appliesWhen={repr r.appliesWhen} unknowns={u.length}"
-- ok topic=pcr-assay-accuracy appliesWhen=CondExpr.var CondVar.pcrAssay unknowns=0

/-! ## Axiom audit: only the standard axioms are allowed
    (propext / Classical.choice / Quot.sound; no sorry / admit / custom axioms). -/

#print axioms parseCondVar
#print axioms parseCondExpr
#print axioms parseDirection
#print axioms parseStrength
#print axioms parseCertainty
#print axioms getOptCondExprField
#print axioms parseRecommendation
#print axioms parseUnknownField
#print axioms parseGuideline

end GuidelineCompiler
