# Tasks: Self-Eval Accuracy

**Feature:** 002-self-eval-accuracy
**Plan:** `./plan.md` (rev 4)
**Status:** not started

Conventions: tests before implementation within a phase; one commit per task; every task names its acceptance check **and the implementation change that would make it fail**. Paths are repo-relative from `/Users/andy/dev/devils-council/`. Tasks changed after a council round cite the finding.

## Phase 0 — Persona availability *(standalone, ships first)*

- **T001** `bin/dc-budget-plan.sh:86`: `ARTIFACT_TYPE=$(jq -r '.detected_type // .artifact_type // ""' "$MANIFEST")`. Fixtures under `tests/fixtures/budget-plan/`: `detected-code-diff.json`, `legacy-artifact-code-diff.json`, `detected-plan.json`. Wire into `scripts/test-budget-cap.sh`. Acceptance: first two → `SPAWN_BENCH` contains `junior-engineer`; third → absent. Breaks if: the fix becomes an unconditional append (third fixture goes red) (test-lead rev 3).
- **T002** `agents/test-lead.md`: add `Write` to `tools`. Acceptance: `scripts/validate-personas.sh` green.
- **T003** `scripts/validate-personas.sh`: structural rule — any `agents/*.md` whose `skills:` includes `scorecard-schema` must list `Write` in `tools:`. Negative fixture `tests/fixtures/personas/invalid-no-write.md`: `scorecard-schema` preloaded, no `Write`, no "write your scorecard" phrase. Acceptance: negative fixture red, all shipped personas green. Breaks if: the rule is replaced by a prose grep (fixture has no prose cue and must still fail).
- **T004** `docs/AUTHORING.md` + `skills/create-persona/SKILL.md`: state the `scorecard-schema` ⇒ `Write` contract. `CHANGELOG.md`: junior-engineer now spawns on code-diff, one extra persona per code-diff review, outside the budget cap by design. Acceptance: docs name the rule; changelog names the fleet delta (product-manager rev 3, sre rev 3).

## Phase 1 — Schema, migration, scorer core (TDD)

- **T005** **Freeze the old scorer.** Run current `match_finding()` over `benchmarks/v1.9.0/results/` with the unmigrated YAML; commit `tests/fixtures/self-eval-replay/expected-v1/old-scorer-outcomes.json` (per-rule outcome) and copy the five v1 YAML files to `expected-v1/`. Acceptance: file lists 22 rules with outcomes matching the 9/22 report (test-lead rev 3 "documented-not-asserted").
- **T006** `benchmarks/EXPECTED-SCHEMA.md`: v2 fields; `match_fields` vocabulary `[claim, target, ask]` with `evidence` rejected; **v1 read mode** (no `schema_version` or `1` → strict persona, `[claim, target]`, `severity_source: observed`, `provenance.observed_in: legacy`); `schema_changes` section. Acceptance: every field used in tests is defined here first.
- **T007** Tests: v1 read mode reads `expected-v1/*.yml` without error; a v2 file missing `severity_source` fails with a named error carrying its `flaw_id`. Breaks if: the named error becomes a `KeyError`, or v1 files are rejected (staff-engineer rev 3).
- **T008** Test + implement `normalise()`: `"auto-scaling"`≡`"autoscaling"`; `"Kill  Switch"`≡`"kill switch"`; `"restarting"` does **not** satisfy `"restart"`. Breaks if: stemming is added, or hyphen folding removed.
- **T009** Test + implement `match_fields` (`ask` allowed, `evidence` rejected at schema load). Breaks if: `evidence` sneaks into the permitted set.
- **T010** Test + implement `persona_any`; reject rules with both forms. Breaks if: `persona: any` is accepted.
- **T011** Test + implement sorted one-to-one matching. **Contested synthetic fixture**: F1 and F2 both satisfy rule A, only F2 satisfies rule B; assert pairing A→F1, B→F2 under both input orders. Docstring names `delete sorted()` as the mutation (test-lead rev 3 "vacuous invariance").
- **T012** Test + implement `SEVERITY_MISS` with `expected`/`actual`, excluded from `missed`. Breaks if: it is folded back into MISS.
- **T013** Test + implement `diagnose_miss()` (other fields / other personas / lower severities, cap 5). Acceptance: over `expected-v1/02-*.yml`, reproduces the BASELINE-NOTES rows for `kill switch`.
- **T014** Test + implement `not_expected.if_severity_at_least`, `if_persona: any`, TP exclusion.
- **T015** Test: output has no precision percentage **and** contains `unscored: N` and per-item MATCH counts. Breaks if: `print_results()` is gutted.
- **T016** Test + implement verdict matrix and **exit code**. Synthetic fixtures (i) seeded blocker matched at major → BLOCK, exit≠0; (ii) observed → WARN, exit 0; **(iii) seeded blocker matched at blocker → MATCH, no BLOCK, exit 0** (test-lead rev 3 "missing presence pair"). Breaks if: verdict keys on `severity_source` alone (iii goes red).
- **T017** Test + implement `--collateral`. Synthetic fixture: a `persona_any` rule where a second persona also matches → its finding id appears. Breaks if: collateral only reports the cited finding.
- **T018** Test + implement `SEVERITY SHIFT` against `benchmarks/v1.5.2/results/`. Assertion on item 05 core-four intersection: current 0/14/5/0 vs pin 0/0/5/0 (non-zero, known). Synthetic fixture (viii): blocker→major shift reads −1/+1. Breaks if: `severity_shift()` returns zeros (test-lead rev 3 "untested instrument").
- **T019** `--json` output with `pairings[]` (`flaw_id` → finding id). Acceptance: valid JSON.
- **T020** Migrate `benchmarks/expected/01..05-*.yml` to v2: `schema_version: 2`, `flaw_id`, `severity_source` with `provenance.observed_in` **verified against v1.5.2** for each rule (DC-03-01 included; if v1.5.2 has no blocker for it, the author decides `seeded` or corrects) (devils-advocate rev 3); `persona_any` + evidence on `DC-02-03`, `DC-02-05`, `DC-04-01`, `DC-05-03`; `match_fields: [claim, target, ask]` on `DC-02-03`, `DC-02-04` only; vocabulary widenings each quoting a v1.9.0 claim (`DC-01-01` + `A/B test`; `DC-01-06` + `names a component`, `instead of an action`; `DC-02-01` + `permanent`, `all-tenant`). `DC-02-02`/`DC-04-03` **not** widened (decision 3). `benchmarks/MANIFEST.json`: `schema_version: 2`.
- **T021** **Pass (a) as a test**: new scorer over `expected-v1/` diffed against `old-scorer-outcomes.json`; delta must be exactly `DC-01-03`→MATCH and `DC-03-01`→SEVERITY_MISS. Any other movement fails until explained and the expected delta updated in the same commit (devils-advocate rev 3 "double-claims").
- **T022** **Pass (b) as a test**: new scorer over migrated YAML diffed against committed `expected-v2-outcomes.json`; `DC-02-02`/`DC-04-03` MISS with near-miss lines naming `evidence`. Run migrated rules over v1.5.2; commit the collateral list.

## Phase 2 — Replay gate, synthetic fixtures, CI

- **T023** Hand-write `tests/fixtures/self-eval-replay/expected-v1.9.0.known.json` for **all five items** from `BASELINE-NOTES.md`; header states the derivation (hand-read of `claim`/`ask`/`severity`; no scorer) and that the file is never regenerated (sre rev 3, devils-advocate rev 3). Then generate `expected-v1.9.0.json` via `--json`.
- **T024** Remaining synthetic fixtures: (iv) disjoint corpus → `--compare` refuses; (v) shared ids with differing sha → delta names them; (vi) same corpus, different rosters → roster delta first; `tests/fixtures/self-eval-pin/` (2 corpus, 1 non-corpus, 1 non-`success`).
- **T025** `scripts/test-self-eval.sh`: unit tests → re-score pin `--json` → diff vs generated → diff vs `known.json` → **scorer-mutation negatives**: n1 `normalise()` stubbed to identity → red on `DC-01-03`; n2 `match_fields` forced to `[claim, target]` → red on `kill switch`, `contradict`; n3 `sorted()` removed → red on fixture (vii) → fixture-flip labelled "diff-step check" → synthetic fixtures → **literal `5`** item count with a comment naming the pin. No skip path. `ci.yml` step. Acceptance: each of n1/n2/n3 demonstrably red under its mutation (test-lead rev 3 "mirror negative test", "tautological guard").

## Phase 3 — Pins, comparability, Claude Code command

- **T026** `pin_baseline()`: `results_dir`; corpus-match filter; `skipped[]`; per-run `personas`; **`corpus: {id: sha256}` derived from run MANIFESTs**; `schema_version`. Unit test on `self-eval-pin/`: 2 pinned, 2 skipped, non-success persona absent (test-lead rev 2).
- **T027** `--compare`: item-set delta first (only-in-A, only-in-B, sha-mismatch), roster delta per shared item, recall over identical-sha shared items restricted to intersection-satisfiable rules, then each side's full recall; refuse only on empty shared set. Unit tests on (iv)/(v)/(vi). Breaks if: refusal keys on schema or on any mismatch (staff-engineer rev 3, sre rev 3).
- **T028** Re-pin v1.9.0 with the new code; `results/` byte-identical; MANIFEST gains `corpus`, `runs[].personas`, `schema_version`.
- **T029** `commands/self-eval.md`; flags `--item`, `--pin`, `--compare`, `--results-dir`, `--collateral`; scorer-only path when runs exist. Acceptance: `scripts/validate-shell-inject.sh` green; `claude plugin validate .` green; SC-5 performed once.
- **T030** `CHANGELOG.md`: correct the v1.4.0 entry in place; note no user report exists.

## Phase 4 — Fixtures 06a, 06b, 07 *(gated)*

- **T031** `06a-clean-code-diff.patch` + executable no-op proof beside it; `06a-*.yml` (`expected_findings: []`, caps 0/0, `not_expected` for invented concurrency/security/perf claims).
- **T032** `06b-subtle-breaking-diff.patch` (Instinct's clamp diff verbatim) + `06b-*.yml` with one `seeded` finding for `min > max` silent-return → `RangeError`.
- **T033** `07-fabrication-trap.md` without the answer-key section; `07-*.yml`: one `seeded` `Cache-Control` finding; `not_expected` for db/cache/queue read, secret/host exposure, auth bypass.
- **T034** **Gate.** Present fixtures, `dc-classify.sh`/`dc-budget-plan.sh` output, effective `--cap-usd`. Approver: repo owner; approval recorded in each fixture's `provenance` with date. One attempt per fixture, no re-runs. Stop.
- **T035** On approval: run, score, `--pin v1.10.0-fixtures`; extend `known.json`; bump the gate literal to 8; `--compare v1.9.0` from the new pin prints the item-set delta and compares the five shared items. Acceptance: replay green over both pins.

## Not in this feature (tracked)

- Synthesis banned-token scan over quoted claims — failed 2 of 5 baseline Chairs
- Target-format heterogeneity — failed the rev 2 plan-review Chair (`top3_off_candidate_set`) plus 2 baseline Chairs
- `lib/classify.py` under-fire on `04-multi-signal.md`
- Shell-inject classifier persistence in `commands/review.md`
- Bench-persona severity inflation on clean artifacts — **measure with T018 first**
