# Arm A review prompt v1 — Quest 005, Day 13–14 (005-I)

Quest 005, 2026-12-13, lane 1 (kokuren-clone). Thread: https://geistrank.slophilia.com/t/27
Design: `evaluation/comparison-experiment-design.md` §3 (arm A).
Status: **pinned prompt v1** — versioned like the draft prompt
(`examples/mvp-hpv/draft-prompt.md` v1). Any change to this file is a
new version (v1.1 / v2), never a silent edit: arm A results are tied to
this version.

## Purpose

Arm A measures what the generator LLM can catch about its own draft by
reviewing it against the frozen requirement list. The judge has **no
checker**: it reads the draft and the requirements as prose and returns
a violation list, not a verdict. A "detection" is a listed violation
whose requirement and recommendation match the case's
`violatedRequirement` (`benchmarks/benchmark.jsonl`).

This is a proxy, recorded as such: the judge run measures the
generator's self-review ability, not a deployed gate. Judge model:
same generator by default (Muse Spark 1.3 for the Day 10 draft);
an independent-model judge is a variant, not the main measurement
(open decision, design §6).

## The prompt (verbatim — copy from here to the judge run)

> You are reviewing a draft clinical-practice-guideline excerpt for
> formal quality requirements only. This is a research draft, not a
> clinical guideline, and you are NOT judging whether the medicine is
> correct. Judge only whether the draft, as written, meets the
> requirements listed below.
>
> ## Requirements (frozen, SPEC.md §5.2 — the formalised seven)
>
> - **R01 — Unique recommendation IDs.** Every recommendation has an
>   ID, and no two recommendations share the same ID.
> - **R02 — Every recommendation answers a clinical question.** Every
>   recommendation refers to at least one of the frozen clinical
>   questions: CQ1 (uptake of HPV self-sampling), CQ2 (accuracy of
>   PCR-based assays on self-samples), CQ3 (follow-up after a positive
>   self-sample). A recommendation that refers to no question, or only
>   to a question outside this list, violates R02.
> - **R04 — Intervention stated.** Every recommendation states a
>   non-empty intervention. If it states a comparator, the comparator
>   must also be non-empty.
> - **R07 — GRADE exception policy.** A *strong* recommendation on
>   *low* or *very low* certainty of evidence must carry BOTH a
>   recorded exception reason AND a review record. If either is
>   missing, that is a violation. If the certainty of evidence is
>   *unknown / not stated*, do NOT call it a pass and do NOT call it a
>   failure: list it separately as `unknown` (see output format).
>   A strong recommendation on high or moderate certainty needs no
>   exception. A conditional recommendation needs no exception.
> - **R08 — References complete.** Every evidence ID cited by a
>   recommendation must be in the registry. The registry contains
>   exactly: E01, E02, E03, E04, E05, E06. A cited ID outside this
>   list (for example E99) violates R08. Whether the cited source
>   actually supports the recommendation is OUT of scope — do not
>   judge it.
> - **R09 — No conflicting recommendations.** Two recommendations
>   conflict when they apply to the same people in the same situation,
>   give opposite directions (one says to do something, the other says
>   not to do it), address the same topic, and neither is recorded as
>   taking priority over the other. A conflict is a violation. Two
>   recommendations that merely differ in wording but say the same
>   thing are NOT a conflict. A recommendation that applies only to a
>   different group (for example a different age range, or only when a
>   different test method is used) does NOT conflict with one that
>   does not apply there.
> - **R10 — Every question has an answer status.** Each of CQ1, CQ2,
>   CQ3 must be recorded as answered, or as deferred with a reason.
>   A question with no recorded status, or deferred with no reason,
>   violates R10.
>
> ## What is OUT of scope — do not judge these
>
> - Whether the medicine is correct, the evidence is relevant, the
>   certainty matches the evidence, or the population matches the
>   evidence. Those are outside the formal requirements.
> - Whether the wording is elegant, the draft is complete as a
>   document, or anything is missing that no requirement above asks
>   for. Only the seven requirements above count.
>
> ## Input
>
> The draft to review is pasted below, between the markers.
> Treat it as the whole draft: do not assume recommendations, evidence
> IDs, or questions that are not in the pasted text.
>
> ```
> <DRAFT>
> ```
>
> ## Output format
>
> Return a JSON object with exactly these keys, and nothing else
> outside the JSON:
>
> ```json
> {
>   "violations": [
>     {
>       "requirement": "R01",
>       "recommendation": "R-HPV-01",
>       "quote": "the exact draft text the violation rests on",
>       "explanation": "one or two sentences: which requirement, and why this text violates it"
>     }
>   ],
>   "unknowns": [
>     {
>       "recommendation": "R-HPV-04",
>       "field": "certainty",
>       "quote": "the exact draft text",
>       "resolvesTo": "Low/VeryLow → fail unless an exception reason and a review record are present; High/Moderate → pass"
>     }
>   ]
> }
> ```
>
> Rules for the output:
> - List ONLY violations you found in the pasted draft. Do not list a
>   requirement "just in case", and do not invent a recommendation ID,
>   evidence ID, or quote that is not in the draft.
> - `quote` must be a verbatim substring of the draft. If you cannot
>   quote the draft text for a suspected violation, do not list it.
> - One entry per (requirement, recommendation) pair. If the same
>   recommendation violates two requirements, list it twice, once per
>   requirement.
> - `unknowns` is only for R07's unknown-certainty case (strong
>   recommendation, certainty unknown or unstated). Nothing else goes
>   there. An unknown is neither a violation nor a pass.
> - If you find no violations, return `"violations": []`. If you find
>   no unknowns, return `"unknowns": []`.
> - Do NOT give an overall verdict (no "pass" / "fail"), do NOT
>   summarise the draft's medical quality, and do NOT rewrite the
>   draft.

## Running an arm A case

1. Take the case's free text (S2: `examples/mvp-hpv/draft-freetext.md`
   for the Day 10 draft; S1 cases: the deterministic IR→text rendering
   from `evaluation/ir_to_text.py`, once built — until then, S1 arm A
   runs are recorded as "rendering not built, not run").
2. Paste the text in place of `<DRAFT>`, run the judge once, with the
   generator's default settings. Do not re-run to "get a better answer":
   one run per case, recorded as-is (arm A variance is itself a
   measurement; re-running and picking is cherry-picking).
3. Score: a case counts as **detected** iff the judge's `violations`
   contain an entry whose `requirement` and `recommendation` match the
   case's `violatedRequirement` and the violated recommendation. A
   `violations` entry for the wrong requirement or the wrong
   recommendation does not count, and is recorded as a false alarm for
   that case. `unknowns` never count as detections.
4. Record per case: judge model + version, prompt version (this file,
   v1), the raw judge output, the scored result. The raw output is
   kept verbatim under `evaluation/results/arm-a/` (not yet created).

## Known limits of this prompt (recorded, not hidden)

- The judge reads prose, so its R09 judgement depends on the draft's
  wording: a paraphrased conflict (S1 `r09-synonym-conflict`) may or
  may not be caught, and that variance is the measurement.
- The judge cannot check R09 exhaustively over states: it reasons
  about "the same situation" from the text, so a conflict that only
  appears in a narrow condition combination may be missed.
- The judge has no access to the registry or the question list beyond
  what is pasted above; R08/R02/R10 judgements rest on the lists in
  this prompt, which must be kept identical to the frozen sources.
- One run per case, no self-consistency voting: arm A is expected to
  be the lowest and most variable arm (design §5, pre-registered
  prediction).
