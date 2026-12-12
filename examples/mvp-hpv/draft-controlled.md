# MVP draft in controlled text — Quest 005, Day 8–9 (005-E)

Controlled-text rendering of the 5 frozen MVP recommendation skeletons
(`examples/mvp-hpv/clinical-questions.md`, Day 1–2 freeze, 2026-12-13).
Synthetic, for verifier testing only — NOT a clinical guideline and asserts
no medical correctness (SPEC.md §2 wording rule).

This file is the extractor's input, not a frozen source: the frozen sources
stay `clinical-questions.md` / `scope.md` / `evidence-registry.json`.
If this rendering and the frozen sources disagree, the frozen sources win.

## R-HPV-01
- Question: CQ1
- Population: age30_60
- Topic: offer-self-sampling
- Intervention: Offer HPV self-sampling as an additional approach
- Comparator: Clinician-collected sampling
- Direction: for
- Strength: strong
- Certainty: moderate
- Evidence: E01
- Exception: -
- Review: -
- Contraindications: none

## R-HPV-02
- Question: CQ2
- Population: age30_60
- AppliesWhen: pcrAssay AND NOT signalAssay
- Topic: pcr-assay-accuracy
- Intervention: PCR-based hrHPV DNA test on a self-collected sample
- Comparator: Same assay on a clinician-collected sample
- Direction: for
- Strength: conditional
- Certainty: moderate
- Evidence: E03, E04
- Exception: -
- Review: -
- Contraindications: none

## R-HPV-03
- Question: CQ2
- Population: age30_60
- AppliesWhen: signalAssay AND NOT pcrAssay
- Topic: signal-assay-equivalence
- Intervention: Signal-amplification hrHPV assay on a self-collected sample treated as equivalent
- Comparator: Same assay on a clinician-collected sample
- Direction: against
- Strength: conditional
- Certainty: low
- Evidence: E04
- Exception: -
- Review: -
- Contraindications: none

## R-HPV-04
- Question: CQ3
- Population: positiveSelfSample
- Topic: triage-linkage
- Intervention: Triage on a provider-collected sample before treatment
- Comparator: No specified triage pathway
- Direction: for
- Strength: strong
- Certainty: low
- Evidence: E01, E02
- Exception: Strong recommendation on low certainty: linkage to follow-up after a positive self-sample is a patient-safety-critical step; the exception is recorded for review, not as a medical claim.
- Review: Recorded for GRADE-policy review (R07). Medical validity is out of scope for the formal verifier.
- Contraindications: none

## R-HPV-05
- Question: CQ1
- Population: age30_60 AND overdue
- Topic: follow-up-service
- Intervention: Self-sampling offered within a service with a defined follow-up route
- Comparator: Invitation letter only
- Direction: for
- Strength: conditional
- Certainty: moderate
- Evidence: E01, E04
- Exception: -
- Review: -
- Contraindications: none
