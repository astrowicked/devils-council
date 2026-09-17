<!-- Council review of plan.md rev 3, run .council/20260917T181536Z-plan, 2026-09-17. Five personas (4 core + test-lead via Haiku classifier), 27 findings, 0 dropped, 0 blocker-severity. Synthesis validator result: FAIL — top3_exceeds_max, top3_anchor_missing, top3_off_candidate_set, top3_off_candidate_set, top3_composite_target, top3_off_candidate_set. test-lead's draft was written by the conductor from its inline response (no Write tool). Rev 4 of plan.md addresses every Top-3 entry and agreement; see plan.md decisions 3, 5, 7, 10–15. -->

## Contradictions

- **Staff Engineer** (staff-engineer-3df0d851): «Pass (a) runs the new scorer over v1 YAML that carries no `severity_source` and no `schema_version: 2`, while decision 5 makes `severity_source` required and the risk table has the scorer refuse on schema mismatch with a named error; the plan needs a second parser path for a fixture whose only job is to run this one test.»
  **Test Lead** (test-lead-64614c83): «Pass (a) asserts that exactly `DC-01-03` flips to MATCH, `DC-03-01` becomes `SEVERITY_MISS`, and 'nothing else moves' — but the plan names no committed machine-readable output from the old `match_finding()` to compare against, and `match_finding()` is deleted in the same phase. The deliverable records both passes in a README. A README is prose; it cannot go red.»
  *Tension:* Staff Engineer's ask deletes pass (a) and the `expected-v1/` fixture in favour of a mechanically-migrated v2 fixture read by one parser; Test Lead's ask keeps the v1 fixture and adds a committed old-scorer output file to diff against it. Devil's Advocate (devils-advocate-b6fd0a26) also wants the old matcher run before deletion. One path removes the artifact the other two build on.

- **Staff Engineer** (staff-engineer-9620c85b): «Phase 5 adds 06a/06b/07 to `corpus_version` and pins `v1.10.0-fixtures`; under this rule `--compare v1.9.0` from that pin refuses because {01..05} differs from {01..05,06a,06b,07}. It is the rev-2 defect (refusing the plan's own named comparison) moved one phase later.»
  **Devil's Advocate** (devils-advocate-39af3f78): «Decision 13 treats equality of sorted item-id lists as sufficient for two pins to be comparable, but corpus_version is an id list, not a content hash; if any corpus/0N-*.md was edited between v1.5.2 and v1.9.0, or the expected/*.yml rules differ (they do: v1 vs migrated v2), --compare runs and reports a recall delta over artifacts and rules that are not the same thing under the same id.»
  *Tension:* Staff Engineer says the decision-13 comparability check is too strict (refuse only on an empty item intersection); Devil's Advocate says it is too loose (id equality is not content equality). Same refusal rule, opposite directions.

- **Staff Engineer** (staff-engineer-d434428e): «`severity_shift()` is implemented and tested in Phase 1 but its input is the compared pin, which `--compare` only learns to read in Phase 3; and decision 15 rules persona-behaviour tuning out of this milestone, so the histogram has no consumer until a later one.»
  **Test Lead** (test-lead-6152d549): «A `severity_shift()` that emits an all-zero histogram passes a test that only checks the line appears. The presence assertion the plan asks for elsewhere is exactly what's missing here: a fixture where the number is non-zero and known.»
  *Tension:* Staff Engineer wants the instrument moved to Phase 3 or cut from v1.10; Test Lead wants a new synthetic fixture (v) built to prove it. Spending a fixture on a function one persona wants deleted is a trade the plan has not named.

- **Product Manager** (product-manager-3bfde863): «A self-eval BLOCK that blocks nothing named (a release tag? a persona edit merging? a CHANGELOG entry?) is an exit code with no stakeholder behind it, and the whole seeded-vs-observed distinction is calibrated against a consumer the plan has not identified.»
  **Devil's Advocate** (devils-advocate-64115d7e): «Decision 5 asserts every existing golden severity is observed, yet decision 4 says the golden set rates the item 03 token lifetime blocker while the run rated it major; no run in this plan is named that produced blocker, so either an earlier pin did (and the plan should cite it) or the author planted it, which is the plan's own definition of seeded, and under D-1 a seeded blocker under-called is BLOCK, not the SEVERITY_MISS/WARN that known.json is being hand-written to expect.»
  *Tension:* Product Manager's ask includes downgrading the BLOCK machinery to a report line if nobody acts on it; Devil's Advocate, joined by Test Lead (test-lead-82f16d67), wants the BLOCK path exercised harder because real data may already trip it. Whether BLOCK is load-bearing or decorative is unresolved.

## Top-3 Blocking Concerns

No finding carries severity blocker; the candidate set is the targets raised by two or more distinct personas.

1. **SRE** (sre-fac4a1f1) — target `## Design decisions — 10`: the hand-written anchor covers items 03 and 05 only, so the red-gate resolution path for items 01, 02 and 04 is regenerate-and-commit. sev=major. Devil's Advocate (devils-advocate-355c36f7) adds that known.json's own derivation is unstated and may be the old scorer's output re-typed; Test Lead (test-lead-32a86161) adds that the negative test mutates the fixture, never the scorer. Candidate because three personas raised decision 10.

2. **Staff Engineer** (staff-engineer-3df0d851) — target `Phase 1 — Scorer core (TDD)`: pass (a) runs the new scorer over v1 YAML that decision 5 and the rollback row say it must refuse, so the test needs a parser path nothing else uses. sev=major. Test Lead (test-lead-64614c83) raises the same pass from the other side: "nothing else moves" has no committed machine-readable baseline and lives in a README. Devil's Advocate (devils-advocate-b6fd0a26) notes the two-row acceptance criterion assumes no double-matched finding, unchecked. Candidate because three personas raised Phase 1 pass (a).

3. **Product Manager** (product-manager-3bfde863) — target `## Design decisions #5`: BLOCK/WARN has no named consumer and gates nothing named. sev=major. Devil's Advocate (devils-advocate-64115d7e) raises the same decision from the data side: the blanket `severity_source: observed` is unproven for DC-03-01 and may put item 03 on the BLOCK path today. Candidate because two personas raised decision 5.

## Agreements

- **Decision 11 item-count assertion must not read the live MANIFEST**: SRE (sre-3811b04e) says it goes red wrongly when Phase 5 bumps the roster 5 to 8; Test Lead (test-lead-311e4f53) says it stays green wrongly when MANIFEST and results are truncated together. Same root, same fix: bind to the pin's recorded roster or a literal. Staff Engineer (staff-engineer-5df76799) independently asks to drop `corpus_version` from MANIFEST.json and have `pin_baseline()` record what it scored; compatible.
- **Phase 0 / Phase 1 split manufactures its own risk row**: Staff Engineer (staff-engineer-86044294) and SRE (sre-040595b9) agree the mitigation lives in a scorer that does not exist during the window it covers, and both name landing Phases 0 and 1 together as the fix. Both also ask that the persona-availability one-liners ship as their own commit (staff-engineer-86044294, sre-8ef7291a).
- **Phase 0 one-liners have fleet-wide effect**: SRE (sre-8ef7291a) and Product Manager (product-manager-988bfc5c) agree the fixes are framed as one-persona repairs but change behaviour for every code-diff review and every persona author. Test Lead (test-lead-bff31ed1) adds the `dc-budget-plan.sh:86` test has no negative case.
- **Phase 5 gate cannot refuse**: SRE (sre-49696910) and Devil's Advocate (devils-advocate-67e9fad1) agree the cost record has no ceiling and no retry rule, so the signer is signing a formula. Product Manager (product-manager-2185c6c7) adds that this is the only named sign-off in the plan and it does not cover golden-rule edits.
- **The rule author's judgement is unbounded**: Product Manager (product-manager-2185c6c7) and Devil's Advocate (devils-advocate-f5e6becb) converge; PM because no person holds the role, DA because no rule separates a vocabulary miss from a persona-adjacency miss.
- **Decision 10 leaves items 01/02/04 unanchored**: SRE (sre-fac4a1f1), Devil's Advocate (devils-advocate-355c36f7) and Test Lead (test-lead-32a86161) reach the same three items from three angles (regeneration rule, provenance, scorer-mutation negative test); the asks are additive, not competing.

## Also Raised

Leftover candidate-set entries (targets raised by two or more personas) not carried into the Top-3:

- staff-engineer: ## Design decisions (decision 13 `--compare` refusal) — staff-engineer-9620c85b — major
- devils-advocate: ## Design decisions (13) — devils-advocate-39af3f78 — major
- sre: ## Design decisions — 11 — sre-3811b04e — major
- test-lead: ## Design decisions — decision 11 (item-count assertion) — test-lead-311e4f53 — minor
- sre: ## Risks — Phase 0 YAML lands before the scorer that reads it — sre-040595b9 — major
- devils-advocate: ## Risks — devils-advocate-f5e6becb — major
- staff-engineer: ## Risks — staff-engineer-86044294 — minor
- product-manager: ## Risks — product-manager-2185c6c7 — minor
- sre: ## Architecture / phases — Phase 0 — sre-8ef7291a — minor
- product-manager: ## Architecture / phases — Phase 0 — product-manager-988bfc5c — nit
- staff-engineer: Phase 0 — Schema and prerequisites — staff-engineer-5df76799 — minor
- test-lead: Phase 0 — `bin/dc-budget-plan.sh:86` unit test — test-lead-bff31ed1 — minor
- sre: ## Architecture / phases — Phase 5 — sre-49696910 — minor
- devils-advocate: ## Architecture / phases (Phase 5) — devils-advocate-67e9fad1 — minor
- staff-engineer: ## Design decisions (`severity_shift()`) — staff-engineer-d434428e — minor
- test-lead: Phase 1 — tests first, `SEVERITY SHIFT` line — test-lead-6152d549 — minor

Outside the candidate set, two single-persona majors: test-lead-64df5c80 (decision 12 shuffle-invariance test passes with the sort deleted unless a contest exists) and test-lead-82f16d67 (Phase 2 fixtures never check the "not under-called, no BLOCK" half of D-1). Two single-persona minors: product-manager-d140735c (decision 15 scope change has a date and no decider) and devils-advocate-b6fd0a26 (cited above under Top-3 #2).

## Raw Scorecards

- [staff-engineer.md](./staff-engineer.md)
- [sre.md](./sre.md)
- [product-manager.md](./product-manager.md)
- [devils-advocate.md](./devils-advocate.md)
- [test-lead.md](./test-lead.md)
