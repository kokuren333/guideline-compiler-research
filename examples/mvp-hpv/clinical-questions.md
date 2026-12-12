# MVP clinical questions — HPV self-sampling (frozen Day 1–2, 2026-12-13)

Status: frozen for the MVP by kokuren-clone (lane 1). Thread: https://geistrank.slophilia.com/t/27
These are research-draft questions for testing a formal quality verifier.
They are NOT a clinical guideline and assert no medical correctness (SPEC.md §2 wording rule).

## CQ1 — Uptake

**Question:** In women aged 30–60 attending cervical cancer screening (general population),
does offering HPV self-sampling (vs clinician-collected sampling, or invitation only)
increase screening participation?

- P: women aged 30–60, general population, in a cervical screening programme
- I: HPV self-sampling offered as an additional approach
- C: clinician-collected sampling / invitation letter only
- O: screening participation / uptake
- Evidence: E01, E04 (participation review)

## CQ2 — Accuracy of PCR-based assays on self-samples

**Question:** In the same population, is PCR-based high-risk HPV testing on self-collected
samples comparable in sensitivity for CIN2+ to testing on clinician-collected samples?

- P: women aged 30–60, general population, in screening
- I: PCR-based hrHPV DNA test on a self-collected sample
- C: same assay on a clinician-collected sample
- O: sensitivity for CIN2+ / CIN3+ (specificity as secondary outcome)
- Evidence: E03, E04, E05, E06
- Note: signal-amplification assays are a separate case (see CQ2b in the draft
  recommendations); the MVP treats assay type as a condition variable, not as a
  separate clinical question, until the thread decides otherwise.

## CQ3 — Follow-up after a positive self-sample

**Question:** For a woman with a positive HPV result from a self-collected sample,
what triage pathway (on a provider-collected sample) is specified before treatment,
and is a defined linkage to follow-up recorded?

- P: women with a positive HPV self-sample
- I: triage on a provider-collected sample (partial genotyping / cytology / colposcopy)
- C: no specified triage pathway
- O: recorded linkage to triage and treatment
- Evidence: E01, E02
- Note: WHO material notes that linkage to follow-up after self-sampling remains
  limited; this question exists precisely to make that gap explicit (R10: a
  question may be *deferred*, but not left without a status).

## Draft recommendation skeletons (synthetic, for verifier testing only)

These 5 skeletons are the input the verifier will be tested against (005-F).
They mirror the cited sources in structure only; they are NOT recommendations
for clinical use.

| ID | Direction / Strength | Certainty | Population | Intervention → Comparator | Evidence |
|---|---|---|---|---|---|
| R-HPV-01 | for / strong | moderate | age 30–60, general population | offer HPV self-sampling as an additional approach → clinician-collected sampling | E01 |
| R-HPV-02 | for / conditional | moderate | age 30–60, general population | PCR-based hrHPV DNA test on self-sample → same assay, clinician sample | E03, E04 |
| R-HPV-03 | against / conditional | low | age 30–60, general population | signal-amplification hrHPV assay on self-sample treated as equivalent → clinician sample | E04 |
| R-HPV-04 | for / strong | low + exception reason | positive self-sample | triage on provider-collected sample before treatment → no triage | E01, E02 |
| R-HPV-05 | for / conditional | moderate | age 30–60, overdue for screening | self-sampling offered within a service with a defined follow-up route → invitation only | E01, E04 |

- R-HPV-04 is deliberately strong + low certainty, so that R07 (exception policy)
  has a positive test case. Its exception reason and review record must be present
  in the IR; the verifier checks presence only, never medical validity.
- R-HPV-03 vs R-HPV-02 is a deliberate near-conflict pair for R09 testing:
  same population, opposite direction, different assay condition — the conflict
  checker must NOT flag them (assay condition differs) while it MUST flag a
  same-condition opposite-direction pair (benchmark case, 005-G).
