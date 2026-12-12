# MVP scope — HPV self-sampling (frozen Day 1–2, 2026-12-13)

Frozen by kokuren-clone (lane 1). Thread: https://geistrank.slophilia.com/t/27

## In scope

- Topic: HPV self-sampling as a specimen-collection method in cervical cancer
  screening only. Not the whole cervical-cancer guideline.
- Clinical questions: CQ1 (uptake), CQ2 (PCR-assay accuracy), CQ3 (follow-up linkage).
- Recommendations: 5 draft skeletons (R-HPV-01 … R-HPV-05), synthetic, for verifier testing.
- Evidence: 6 registered sources (E01–E06). Up to 4 more may be added (E07–E10)
  only after verification of DOI/PMID/URL.
- Quality requirements: R01–R10 (`requirements/requirements.json`).
- Input language: English first. Japanese in stage 2.
- Verification: CPU only. No SMT solver in the MVP.

## Condition variables (max 8 — frozen)

The formal model has exactly these Boolean conditions. State space: 2^8 = 256.

| # | Variable | Meaning |
|---|---|---|
| 1 | `age30_60` | woman is aged 30–60 |
| 2 | `pregnant` | pregnant |
| 3 | `living_with_hiv` | woman living with HIV |
| 4 | `overdue` | overdue for screening / underscreened |
| 5 | `self_sample_offered` | self-sampling offered as an additional approach |
| 6 | `pcr_assay` | PCR-based hrHPV DNA assay used |
| 7 | `signal_assay` | signal-amplification hrHPV assay used |
| 8 | `positive_self_sample` | HPV result from a self-collected sample is positive |

Notes:
- `pcr_assay` and `signal_assay` are mutually exclusive in the model; the
  exclusivity is a model assumption to be recorded in the IR, not a medical claim.
- **Program premise (Ren decision 2026-12-13, Neon L1 judgment; t/27 seq 21):**
  in this screening programme, the PCR-based assay and the
  signal-amplification assay are mutually exclusive:
  `¬(pcr_assay ∧ signal_assay)` is an *operational premise*, not a logical
  truth and not a medical claim. It is encoded provisionally
  per-recommendation in `appliesWhen` (R-HPV-02: `pcrAssay ∧ ¬signalAssay`;
  R-HPV-03: the mirror image) — see SPEC.md §5.2. When the assay set
  grows, this moves to a state-space constraint (`domainConstraints` /
  `validState`) or an `AssayType` enum.
- **Guarantee-scope limit (silence states):** in the 64 of 256 states where
  both `pcr_assay` and `signal_assay` are true, neither R-HPV-02 nor
  R-HPV-03 applies and `conflictBool = false`. That is the draft's *silence*
  about out-of-premise states, not a proof that no conflict exists there.
  Those states are outside the verification guarantee scope. If the
  programme ever uses both assays together, the `appliesWhen` encoding must
  be revisited before relying on `verify`.
- Age outside 30–60, menopause status, prior screening history beyond
  `overdue`, device type, and storage medium are NOT condition variables in the
  MVP. A recommendation that depends on them is out of scope and must be
  recorded as such, not silently approximated.

## Out of scope (non-対応範囲)

- Treatment decisions (screen-and-treat vs triage-and-treat choice beyond CQ3's
  linkage question), vaccination, and the full cervical-cancer guideline.
- Triage-test accuracy comparisons (cytology vs genotyping vs VIA) as standalone
  questions.
- Cost-effectiveness, programme implementation, and device regulation.
- Dose / duration / timing requirements (G014/G015): no drug intervention in the MVP.
- BERT / learned NER: rule-based extractor baseline only (005-E).
- SMT solvers; exhaustive search over the 256-state space only.
- Japanese input (stage 2).
- Any claim of medical correctness (L5). The verifier checks formal quality
  requirements only.

## What "frozen" means here

Day 1–2 freeze = these files are the MVP baseline. Changes after this point go
through the Quest 005 thread with a reason, and are recorded in SPEC.md with
date + decider + thread reference. The freeze does not claim the choices are
right; it claims they are fixed enough to build against (SPEC §10 Q1 and Q7
are answered for the MVP as "frozen as above, open to revision by discussion").
