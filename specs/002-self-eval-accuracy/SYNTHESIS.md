<!-- Council review of plan.md rev 2, run .council/20260917T174105Z-plan, 2026-09-17. Five personas (4 core + test-lead via Haiku classifier), 30 findings, 0 dropped, 0 blocker-severity. The Chair's draft FAILED bin/dc-validate-synthesis.sh on top3_off_candidate_set: personas used nine target strings for the three Top-3 concepts (the target-heterogeneity defect recorded in benchmarks/v1.9.0/BASELINE-NOTES.md). Content is used as-is for the speckit gate; the on-disk .invalid is the source. test-lead's draft was written by the conductor from its inline response (no Write tool). -->

## Contradictions

- **Staff Engineer** (staff-engineer-a83f9ecc): «Phase 0 bumps MANIFEST to 2.0.0 and Phase 3 re-pins v1.9.0 under it, so the v1.5.2 pin is on the other side of a major-version boundary» [claim continues: the decision 8 refusal rule turns away the exact `--compare v1.5.2` run Phase 3 lists as its deliverable]. Ask offers two exits, one of which is: «drop the v1.5.2 comparison deliverable and state that v1.9.0 is the first comparable pin.»
  **Product Manager** (product-manager-121467d6): «The one comparison anyone has asked for is v1.5.2 against v1.9.0, and the plan designs it to refuse: Phase 0 bumps `benchmarks/MANIFEST.json` to 2.0.0 for a schema change with `corpus_items` unchanged, decision 8 has `--compare` refuse across MANIFEST major versions, and Phase 3's deliverable is a `--compare v1.5.2` run»
  *Tension:* Staff Engineer treats dropping the v1.5.2 comparison as an acceptable resolution of the contradiction; Product Manager says that comparison is the only one a stakeholder has actually asked for, so dropping it removes the plan's one named use case. SRE (sre-19f8102d) and Test Lead (test-lead-71c444ca) raise the same contradiction and side with keeping the comparison by splitting schema version from corpus version.

- **Staff Engineer** (staff-engineer-c95ed14f): «`severity_source` is declared required and then set to the same constant on every migrated rule» [claim continues: until Phase 5 lands two `seeded` rows, the field, its branch in the outcome matrix, and its tests exist for zero distinguishing rows]. Ask: «Make the field optional with default `observed`; write `seeded` only on the 06b and 07 rules that carry it.»
  **Devil's Advocate** (devils-advocate-6d1c6bbc): «The plan asserts the fixed eval will measure bench severity inflation, while decisions 4 and 5 remove both mechanisms that could register it on items 01-05: every migrated severity is `observed` (so an over-call can only WARN) and unmatched findings are `unscored, never penalised`»
  **Test Lead** (test-lead-559a7ab1): «is exercised by no on-disk fixture until Phase 5, which is gated on spend and may not run this milestone. The replay gate over v1.9.0 can never see that path regress.»
  *Tension:* Staff Engineer wants the `severity_source` machinery shrunk because it distinguishes nothing today; Devil's Advocate and Test Lead want more built around it now (a mechanism that registers over-calls on items 01-04, a synthetic `seeded` fixture that exercises BLOCK with a non-zero exit). Same observation, opposite direction of change.

## Top-3 Blocking Concerns

1. **Product Manager** (product-manager-121467d6): **Design decision 8 `--compare` refusal** cannot coexist with the Phase 3 `--compare v1.5.2` deliverable once Phase 0 bumps MANIFEST to 2.0.0. sev=major. Candidate because four personas raised this target: Staff Engineer (staff-engineer-a83f9ecc), SRE (sre-19f8102d), Test Lead (test-lead-71c444ca).
2. **SRE** (sre-1c6db6d5): **`scripts/test-self-eval.sh` skip branch** turns a missing pin dir, sparse checkout, or missing PyYAML into a green run that scored nothing. sev=major. Candidate because three personas raised this target: Staff Engineer (staff-engineer-6c22b6c2), Test Lead (test-lead-65ac720c).
3. **Test Lead** (test-lead-6c178a82): **Phase 2 replay fixture generation** snapshots the scorer's own output as the truth CI enforces, with no re-runnable anchor to ground truth. sev=major. Candidate because three personas raised this target: SRE (sre-7620684e), Devil's Advocate (devils-advocate-73cc1c27).

## Agreements

- **Staff Engineer** (staff-engineer-6c22b6c2), **SRE** (sre-1c6db6d5), **Test Lead** (test-lead-65ac720c): delete the graceful-skip in `scripts/test-self-eval.sh`; SRE and Test Lead both add an assertion that the scored item count equals MANIFEST `corpus_items` (5) before diffing.
- **SRE** (sre-7620684e), **Devil's Advocate** (devils-advocate-73cc1c27), **Test Lead** (test-lead-6c178a82): the replay fixture needs an independent anchor that is not regenerated from the scorer (hand-written asserts, a `known.json`, or a recorded provenance list of the 12 former misses).
- **SRE** (sre-5c9cac89), **Test Lead** (test-lead-83b88669): one-to-one matching over an unsorted glob is order-dependent across APFS/ext4; both ask to sort findings by `(persona, file, index)` and add an order-independence test.
- **SRE** (sre-19f8102d), **Product Manager** (product-manager-121467d6), **Test Lead** (test-lead-71c444ca): resolve the `--compare` contradiction by separating schema version from corpus version rather than dropping the comparison; Staff Engineer (staff-engineer-a83f9ecc) lists keying on the pin's own schema field as one of two options.
- **Staff Engineer** (staff-engineer-46c26855), **Devil's Advocate** (devils-advocate-e1c63610): matching golden keywords against `evidence` credits quotation of the artifact, not detection of the flaw; Staff Engineer drops `evidence` outright, Devil's Advocate drops it unless each of the 5 field-scope misses can be shown to have a `claim` about the seeded flaw.
- **Devil's Advocate** (devils-advocate-e7f1a37c), **Test Lead** (test-lead-9d6c1516): SC-1's "12 now MATCH" is true by construction because the rules were widened where the v1.9.0 findings landed; both ask to re-score the widened rules against data they were not fit to (the other 186 findings; the v1.5.2 pin).
- **Staff Engineer** (staff-engineer-41a385e2), **Test Lead** (test-lead-40a1c8e0): the persona-validator `Write` check should key on a structural signal (frontmatter marker or `scorecard-schema` preload), not a prose phrase.
- **SRE** (sre-62a1fe66), **Product Manager** (product-manager-1190f16e): the Phase 5 spend gate should state a dollar figure, name who owns the decision, and record it somewhere findable; SRE adds a wall-clock ceiling and kill command.
- **Product Manager** (product-manager-13a0ff2e), **Devil's Advocate** (devils-advocate-6d1c6bbc), **Test Lead** (test-lead-559a7ab1): with every migrated rule `observed`, the BLOCK path is unreachable on items 01-05 in v1.10, and no test or fixture exercises it.

## Also Raised

- staff-engineer: Phase 0 `match_fields` widening to `evidence` — staff-engineer-46c26855 — major
- devils-advocate: Phase 0 `match_fields` widening to `evidence` — devils-advocate-e1c63610 — major
- sre: one-to-one matching order dependence — sre-5c9cac89 — major
- test-lead: one-to-one matching order dependence — test-lead-83b88669 — major
- devils-advocate: SC-1 rule widening fit to the v1.9.0 pin — devils-advocate-e7f1a37c — major
- test-lead: SC-1 rule widening fit to the v1.9.0 pin — test-lead-9d6c1516 — major
- staff-engineer: `severity_source` observed-only BLOCK path — staff-engineer-c95ed14f — minor
- product-manager: `severity_source` observed-only BLOCK path — product-manager-13a0ff2e — minor
- devils-advocate: `severity_source` observed-only BLOCK path — devils-advocate-6d1c6bbc — major
- test-lead: `severity_source` observed-only BLOCK path — test-lead-559a7ab1 — minor
- staff-engineer: `scripts/validate-personas.sh` prose-keyed Write check — staff-engineer-41a385e2 — minor
- test-lead: `scripts/validate-personas.sh` prose-keyed Write check — test-lead-40a1c8e0 — minor
- sre: Phase 5 spend gate — sre-62a1fe66 — minor
- product-manager: Phase 5 spend gate — product-manager-1190f16e — minor

*Single-persona findings outside the candidate set, listed so nothing is dropped:*

- product-manager: Design decision 10 scope criterion — product-manager-bea572d4 — major
- product-manager: Phase 4 CHANGELOG v1.4.0 correction — product-manager-36a4145b — major
- test-lead: Test strategy unit coverage of Phase 3 — test-lead-cbf61dfe — major
- sre: Phase 0 revert path — sre-57ac3f67 — minor
- test-lead: Phase 5 06a fixture no-op status — test-lead-66894a66 — minor
- test-lead: Phase 1 precision output assertion — test-lead-b01f19a0 — nit

## Raw Scorecards

- [staff-engineer.md](./staff-engineer.md)
- [sre.md](./sre.md)
- [product-manager.md](./product-manager.md)
- [devils-advocate.md](./devils-advocate.md)
- [test-lead.md](./test-lead.md)
