# Guideline draft — deterministic IR rendering (research use only)

Rendered deterministically from IR JSON by evaluation/ir_to_text.py v1 (arm C, Day 13-14 comparison experiment). This is a rendering of a formal-model document for the extraction-loss measurement; it asserts no medical correctness and is not a clinical guideline (SPEC.md §2).
Source: r09-priority-resolves.json (SHA-256 7e997783dfe8e2e2d7fe8853c3ac29164f8e250ec954fa228fa6894e62ea1909).

## Overview

This mini-guideline covers HPV self-sampling as a specimen-collection method in cervical cancer screening.

## Recommendation R-HPV-01 — Offer HPV self-sampling as an additional approach

This recommendation addresses CQ1.
It applies to women aged 30-60.
The intervention is Offer HPV self-sampling as an additional approach, compared with Clinician-collected sampling.
The direction is for the intervention, the strength is strong, and the certainty is moderate.
The evidence is E01.
The topic is offer-self-sampling.

## Recommendation R-HPV-02 — PCR-based hrHPV DNA test on a self-collected sample

This recommendation addresses CQ2.
It applies to women aged 30-60.
It applies when (a PCR-based assay is used) and (not (a signal-amplification assay is used)).
The intervention is PCR-based hrHPV DNA test on a self-collected sample, compared with Same assay on a clinician-collected sample.
The direction is for the intervention, the strength is conditional, and the certainty is moderate.
The evidence is E03 and E04.
The topic is pcr-assay-accuracy.

## Recommendation R-HPV-03 — Signal-amplification hrHPV assay on a self-collected sample treated as equivalent

This recommendation addresses CQ2.
It applies to women aged 30-60.
It applies when (a signal-amplification assay is used) and (not (a PCR-based assay is used)).
The intervention is Signal-amplification hrHPV assay on a self-collected sample treated as equivalent, compared with Same assay on a clinician-collected sample.
The direction is against the intervention, the strength is conditional, and the certainty is low.
The evidence is E04.
The topic is signal-assay-equivalence.

## Recommendation R-HPV-04 — Triage on a provider-collected sample before treatment

This recommendation addresses CQ3.
It applies to a positive HPV self-sample.
The intervention is Triage on a provider-collected sample before treatment, compared with No specified triage pathway.
The direction is for the intervention, the strength is strong, and the certainty is low.
The evidence is E01 and E02.
The topic is triage-linkage.
Exception reason: Strong recommendation on low certainty: linkage to follow-up after a positive self-sample is a patient-safety-critical step; the exception is recorded for review, not as a medical claim.
Review record: Recorded for GRADE-policy review (R07). Medical validity is out of scope for the formal verifier.

## Recommendation R-HPV-05 — Self-sampling offered within a service with a defined follow-up route

This recommendation addresses CQ1.
It applies to (women aged 30-60) and (overdue for screening).
The intervention is Self-sampling offered within a service with a defined follow-up route, compared with Invitation letter only.
The direction is for the intervention, the strength is conditional, and the certainty is moderate.
The evidence is E01 and E04.
The topic is follow-up-service.

## Recommendation R-HPV-06 — Offer HPV self-sampling as an additional approach

This recommendation addresses CQ1.
It applies to women aged 30-60.
The intervention is Offer HPV self-sampling as an additional approach, compared with Clinician-collected sampling.
The direction is against the intervention, the strength is conditional, and the certainty is moderate.
The evidence is E01.
The topic is offer-self-sampling.
This recommendation takes priority over R-HPV-01.
