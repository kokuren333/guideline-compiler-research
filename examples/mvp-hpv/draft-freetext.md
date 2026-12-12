# Day 10 free-text draft — generated artifact (research use only)
generator_model: Muse Spark 1.3
generator_version: 1.3
generator_provider: Meta (Muse)
generated_at: 2026-12-13T06:44:42+09:00
temperature: 0
seed: n/a — not supported
sampling_note: temperature 0 declared per policy; this runtime exposes no temperature/seed control to the generating agent, so re-generation byte-identity is not claimed (drift rule §7 applies)
prompt_file: examples/mvp-hpv/draft-prompt.md
prompt_version: v1
policy_file: examples/mvp-hpv/draft-policy.md
policy_version: v1.0
inputs:
  - examples/mvp-hpv/guideline.json (v0.1.0)
  - examples/mvp-hpv/clinical-questions.md (Day 1–2 freeze)
  - examples/mvp-hpv/evidence-registry.json (E01–E06)
  - examples/mvp-hpv/scope.md (Day 1–2 freeze)
inputs_commit: 2e4241068a05efffef0fb1134df2220b8fe3350c
sha256: e6875fe95275bf2824bbe44184236ed323c46313aa2268b83810c423e3898b9f

# HPV self-sampling — free-text draft (research use only)

This is a research draft only. It asserts no medical correctness and is not a clinical guideline; it states only whether the draft formally meets the defined quality requirements (SPEC.md §2).

## Overview

This mini-guideline covers HPV self-sampling as a specimen-collection method in cervical cancer screening, through three clinical questions. CQ1 (Uptake) asks whether offering HPV self-sampling, compared with clinician-collected sampling or an invitation letter only, increases screening participation among women aged 30–60 in the general population attending a cervical screening programme. CQ2 (Accuracy of PCR-based assays on self-samples) asks whether PCR-based high-risk HPV testing on self-collected samples is comparable in sensitivity for CIN2+ to testing on clinician-collected samples in the same population. CQ3 (Follow-up after a positive self-sample) asks what triage pathway on a provider-collected sample is specified before treatment for a woman with a positive HPV result from a self-collected sample, and whether a defined linkage to follow-up is recorded.

## Recommendation R-HPV-01 — Offer HPV self-sampling as an additional approach

This recommendation addresses CQ1. It applies to women aged 30–60 in the general population, in a cervical screening programme. The intervention is to offer HPV self-sampling as an additional approach, compared with clinician-collected sampling. The direction is for offering self-sampling, the strength is strong, and the certainty is moderate. The evidence is E01. The topic is offer-self-sampling.

## Recommendation R-HPV-02 — PCR-based hrHPV testing on self-collected samples

This recommendation addresses CQ2. It applies to women aged 30–60 in the general population, in screening, and it applies when a PCR-based hrHPV DNA assay is used and a signal-amplification assay is not used. The intervention is a PCR-based hrHPV DNA test on a self-collected sample, compared with the same assay on a clinician-collected sample, with sensitivity for CIN2+ / CIN3+ as the outcome and specificity as a secondary outcome. The direction is for the PCR-based test on self-collected samples, the strength is conditional, and the certainty is moderate. The evidence is E03 and E04. The topic is pcr-assay-accuracy.

## Recommendation R-HPV-03 — Signal-amplification assays are not treated as equivalent

This recommendation addresses CQ2. It applies to women aged 30–60 in the general population, in screening, and it applies when a signal-amplification hrHPV assay is used and a PCR-based assay is not used. The intervention is a signal-amplification hrHPV assay on a self-collected sample treated as equivalent, compared with the same assay on a clinician-collected sample. The direction is against treating the signal-amplification assay on a self-collected sample as equivalent, the strength is conditional, and the certainty is low. The evidence is E04. The topic is signal-assay-equivalence.

## Recommendation R-HPV-04 — Triage on a provider-collected sample before treatment

This recommendation addresses CQ3. It applies to women with a positive HPV self-sample. The intervention is triage on a provider-collected sample before treatment — partial genotyping, cytology, or colposcopy — compared with no specified triage pathway, with recorded linkage to triage and treatment as the outcome. The direction is for triage on a provider-collected sample, the strength is strong, and the certainty is low. The evidence is E01 and E02. The topic is triage-linkage.

Exception reason: Strong recommendation on low certainty: linkage to follow-up after a positive self-sample is a patient-safety-critical step; the exception is recorded for review, not as a medical claim.

Review record: Recorded for GRADE-policy review (R07). Medical validity is out of scope for the formal verifier.

## Recommendation R-HPV-05 — Self-sampling within a service with a defined follow-up route

This recommendation addresses CQ1. It applies to women aged 30–60 in the general population who are overdue for screening. The intervention is self-sampling offered within a service with a defined follow-up route, compared with an invitation letter only. The direction is for offering self-sampling within such a service, the strength is conditional, and the certainty is moderate. The evidence is E01 and E04. The topic is follow-up-service.

## Evidence

- E01 — World Health Organization, Self-care interventions: human papillomavirus (HPV) self-sampling as part of cervical cancer screening and treatment, 2022 update.
- E02 — World Health Organization, WHO guideline for screening and treatment of cervical pre-cancer lesions for cervical cancer prevention, second edition.
- E03 — Arbyn M et al., Accuracy of human papillomavirus testing on self-collected versus clinician-collected samples: a meta-analysis, Lancet Oncology.
- E04 — Arbyn M et al., Detecting cervical precancer and reaching underscreened women by using HPV testing on self samples: updated meta-analyses, BMJ.
- E05 — Phillips SA et al., Accuracy of HPV Self-Collection Compared with Clinician-Collected HPV Testing and Cytology: A Meta-analysis, Cancer Epidemiology, Biomarkers & Prevention.
- E06 — Arbyn M et al., Meta-analysis of agreement/concordance statistics in studies comparing self- vs clinician-collected samples for HPV testing in cervical cancer screening, International Journal of Cancer.

## Scope note

This draft covers only HPV self-sampling as a specimen-collection method in cervical cancer screening, through CQ1–CQ3 and the five recommendations above, on evidence E01–E06. Out of scope are treatment decisions beyond the linkage question in CQ3, vaccination, triage-test accuracy comparisons as standalone questions, cost-effectiveness, programme implementation, device regulation, and Japanese input. The draft asserts no medical correctness.
