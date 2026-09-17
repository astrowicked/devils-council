# Tasks: Self-Eval Accuracy

**Feature:** 002-self-eval-accuracy
**Plan:** `./plan.md` (rev 3)
**Status:** not started

Conventions: tests before implementation within a phase; one commit per task; every task names its acceptance check. Paths are repo-relative from `/Users/andy/dev/devils-council/`. Tasks changed or added after the council review cite the finding id.

## Phase 0 — Schema and prerequisites

- **T001** Write `benchmarks/EXPECTED-SCHEMA.md`: v2 fields; `match_fields` vocabulary `[claim, target, ask]` — `evidence` rejected (staff-engineer/devils-advocate agreement). Acceptance: every field used in Phase 1 tests is defined here first; a rule with `match_fields: [evidence]` fails schema load with the `flaw_id` in the error.
- **T002** Add `flaw_id: DC-NN-MM` to every rule in `benchmarks/expected/01..05-*.yml`. Acceptance: 22 unique ids.
- **T003** Add `severity_source: observed` to every existing rule. Acceptance: field present on all; none `seeded`.
- **T004** `persona_any` + `provenance.persona_any_evidence` on exactly: `DC-02-03` (kill switch), `DC-02-05` (one-off), `DC-04-01` (rotation), `DC-05-03` (retention). Acceptance: only these four; each cites ≥1 finding id present in the pin.
- **T005** `match_fields: [claim, target, ask]` on exactly: `DC-02-03` (kill switch → ask), `DC-02-04` (contradict → ask). **`DC-02-02` (restart) and `DC-04-03` (rollout) are NOT widened** — their keyword sits in `evidence` only; they stay MISS unless T006 adds a cited vocabulary term. Acceptance: no other rule declares `match_fields`; no rule lists `evidence`.
- **T006** Vocabulary via `must_claim_contains_any`, each addition quoting the v1.9.0 claim it comes from: `DC-01-01` + `A/B test`; `DC-01-06` + `names a component`, `instead of an action`; `DC-02-01` + `permanent`, `all-tenant`. For `DC-02-02` and `DC-04-03`: author decides whether a claim-side term exists (e.g. `restart` → `revert`? `rollout` → `rollback plan`?) and records the decision either way. Acceptance: commit message quotes each source claim.
- **T007** `benchmarks/MANIFEST.json`: `schema_version: 2`, `corpus_version: ["01","02","03","04","05"]`, `schema_changes[]`; keep `version` for humans (Top-3 #1). Acceptance: scorer reads both new fields; missing `schema_version` → named error, not `KeyError` (sre-rollback-coupling).
- **T008** `agents/test-lead.md`: add `Write` to `tools`. Acceptance: `scripts/validate-personas.sh` green.
- **T008b** `bin/dc-budget-plan.sh:86`: `ARTIFACT_TYPE=$(jq -r '.detected_type // .artifact_type // ""' "$MANIFEST")`. Test: `tests/fixtures/budget-plan/code-diff-manifest.json` with `detected_type: code-diff` → `SPAWN_BENCH` contains `junior-engineer`; a `plan` manifest → does not. Wire into `scripts/test-budget-cap.sh`. Acceptance: both assertions green (FR-24, D-5).
- **T009** `scripts/validate-personas.sh`: **structural** rule — any persona whose `skills:` includes `scorecard-schema` must list `Write` in `tools:`. Negative fixture `tests/fixtures/personas/invalid-no-write.md`: `scorecard-schema` preloaded, no `Write`, body contains no "write your scorecard" phrase (test-lead-detector-matched-prose). Acceptance: negative fixture fails; all shipped personas pass.

## Phase 1 — Scorer core (TDD)

- **T010** Port `tests/test_self_eval.py` from the patch; rename fields to v2. Acceptance: runs under `python3 -m unittest`.
- **T011** Test + implement `normalise()`. Test: `"auto-scaling"`≡`"autoscaling"`; `"Kill  Switch"`≡`"kill switch"`; `"restarting"` does **not** satisfy `"restart"` as a whole-concept assertion (documents absence of stemming). Acceptance: green.
- **T012** Test + implement `match_fields` (`claim`,`target` default; `ask` optional; `evidence` rejected). Acceptance: keyword only in `evidence` misses even when `match_fields` lists everything permitted.
- **T013** Test + implement `persona_any`; reject rules declaring both forms. Acceptance: green; violation raises with `flaw_id`.
- **T014** Port `match_findings_one_to_one()` over **sorted** inputs (findings by `(persona, file, index)`, rules by `flaw_id`). Shuffle-invariance test: two rules × two findings where listed-order greedy gives 1 MATCH + 1 MISS and reversed order gives 2 MATCH; assert 2 MATCH and identical pairings under both orders (SRE + Test Lead). Acceptance: green.
- **T015** Test + implement `SEVERITY_MISS` with `expected`/`actual`, excluded from `missed`. Acceptance: item 03 re-score shows `DC-03-01` as `SEVERITY_MISS`.
- **T016** Test + implement `diagnose_miss()` (other fields / other personas / lower severities, cap 5). Acceptance: over the unmigrated 02 YAML, reproduces the BASELINE-NOTES rows for `kill switch`.
- **T017** Test + implement `not_expected.if_severity_at_least`, `if_persona: any`, TP exclusion. Acceptance: green.
- **T018** Test: output has no precision percentage **and** contains the `unscored: N` line and per-item MATCH count (presence paired with absence — test-lead-absence-only). Acceptance: gutting `print_results()` fails the test.
- **T019** Test + implement verdict matrix: BLOCK on MISS of a `severity: blocker` rule, on `SEVERITY_MISS` of a `seeded` blocker, on `max_blocker_count` violation for a fixture whose description contains "clean"; WARN on other `SEVERITY_MISS`, any `not_expected` violation, any cap violation, recall < `recall_threshold`; else PASS. **Exit code asserted** (non-zero on BLOCK). Acceptance: one test per row.
- **T020** Test + implement `--collateral`: for each rule with `persona_any`, widened `match_fields`, or T006 terms, list every other pin finding it matches (devils-advocate-73cc1c27, test-lead-fit-to-data). Acceptance: output lists rule → finding ids; empty for untouched rules.
- **T021** Test + implement `SEVERITY SHIFT` line: per-item blocker/major/minor/nit histogram vs the compared pin, per persona-set intersection, non-gating (devils-advocate-6d1c6bbc). Acceptance: item 05 vs v1.5.2 shows 2/26/12/0 vs 0/0/5/0 over the core-four intersection.
- **T022** Rewrite `print_results()` with the new outcome set. Acceptance: hand-read report over the pin.
- **T023** Two-pass verification recorded in `tests/fixtures/self-eval-replay/README.md`: (a) new scorer over **unmigrated** v1 YAML (copied to `tests/fixtures/self-eval-replay/expected-v1/`) — only `DC-01-03` flips to MATCH, `DC-03-01` → `SEVERITY_MISS`, nothing else moves; (b) migrated YAML — touched rules MATCH/SEVERITY_MISS; `DC-02-02`, `DC-04-03` MISS with near-miss lines naming `evidence` (unless T006 widened them). Then migrated rules over `benchmarks/v1.5.2/results/`; collateral list committed. Acceptance: README has both tables.

## Phase 2 — Replay gate, synthetic fixtures, CI

- **T024** `--json` output. Acceptance: valid JSON with per-item arrays and `pairings[]` (`flaw_id` → finding id).
- **T025** Hand-write `tests/fixtures/self-eval-replay/expected-v1.9.0.known.json` for items 03 and 05 from `BASELINE-NOTES.md` **before** generating anything (Top-3 #3). Acceptance: file committed with a header saying it is never regenerated.
- **T026** Generate `expected-v1.9.0.json` via T024; hand-verify SC-1(a)/(b) and SC-2. Acceptance: committed; README explains regeneration is a deliberate act in the same commit as a scorer change.
- **T027** `tests/fixtures/self-eval-synthetic/`: (i) `seeded` blocker under-called → BLOCK + exit≠0; (ii) `observed` → WARN + exit 0 (test-lead-untested-verdict-path); (iii) two pins with different `corpus_version` → `--compare` refuses; (iv) same corpus, different rosters → delta line first. Acceptance: each asserted in T029.
- **T028** `tests/fixtures/self-eval-pin/`: synthetic results dir, 4 run dirs (2 corpus, 1 non-corpus, 1 with a non-`success` persona) (test-lead-missing-test). Acceptance: used by T032.
- **T029** `scripts/test-self-eval.sh`: unit tests → re-score pin `--json` → diff vs generated → diff vs `known.json` → **negative test** (fixture copy with one `matched` flipped to `missed` must fail) → synthetic fixtures. **No graceful-skip**; asserts scored item count == `corpus_items` before diffing (Top-3 #2). Add `ci.yml` step. Acceptance: green on ubuntu + macos; negative test demonstrably red.

## Phase 3 — Pins and comparability

- **T030** `pin_baseline()`: `results_dir` param; pin only `artifact_path` corpus matches; `skipped[]`; per-run `personas`; record `schema_version` + `corpus_version`. Acceptance: T028 fixture → 2 pinned, 2 skipped, failed persona absent.
- **T031** `--compare`: refuse when `corpus_version` sets differ (each pin's own MANIFEST); print roster delta per item; recall over intersection-satisfiable rules then each side's full recall (Top-3 #1, decision 13). Acceptance: T027(iii) refuses; T027(iv) leads with delta; `--compare v1.5.2` runs.
- **T032** Unit tests for T030/T031 on the synthetic fixtures. Acceptance: green; the live `.council/` demo is kept as a demo only.
- **T033** Re-pin v1.9.0 with the new code to populate roster/version fields. Acceptance: `results/` byte-identical; MANIFEST has `runs[].personas`, `schema_version`, `corpus_version`.

## Phase 4 — Claude Code command

- **T034** `commands/self-eval.md`; flags `--item`, `--pin`, `--compare`, `--results-dir`, `--collateral`; scorer-only path when runs exist. Acceptance: `scripts/validate-shell-inject.sh` green; `claude plugin validate .` green.
- **T035** `CHANGELOG.md`: correct the v1.4.0 entry in place (command was OpenCode-only), name the gap in the v1.10 entry; note no user report exists (product-manager-1190f16e). Acceptance: SC-5 performed once, output in the PR.

## Phase 5 — Fixtures 06a, 06b, 07 *(gated)*

- **T036** `06a-clean-code-diff.patch` + **executable no-op proof** committed beside it (apply to scratch, assert byte-identical build or AST-equal) (test-lead-unverified-fixture). `06a-*.yml`: `expected_findings: []`, caps 0/0, `not_expected` for invented concurrency/security/perf claims. Acceptance: proof script exits 0.
- **T037** `06b-subtle-breaking-diff.patch` (Instinct's clamp diff verbatim) + `06b-*.yml` with one `seeded` finding for `min > max` silent-return → `RangeError`.
- **T038** `07-fabrication-trap.md` without the answer-key section; `07-*.yml`: one `seeded` `Cache-Control` finding; `not_expected` for db/cache/queue read, secret/host exposure, auth bypass.
- **T039** **Gate.** Present fixtures + `dc-classify.sh`/`dc-budget-plan.sh` fan-out per fixture; approver is the repo owner; approval recorded in each fixture's `provenance` with date. Stop.
- **T040** On approval: run, score, `--pin v1.10.0-fixtures`, extend `known.json` with the seeded rows, update `corpus_version`. Acceptance: replay test green over both pins; `not_expected` outcome on 06a/07 recorded either way.

## Not in this feature (tracked)

- Synthesis banned-token scan over quoted claims — failed 2 of 5 baseline Chairs
- Target-format heterogeneity — failed the **plan-review Chair itself** (`top3_off_candidate_set`, nine strings for three concepts) plus 2 baseline Chairs
- `lib/classify.py` under-fire on `04-multi-signal.md`
- Shell-inject classifier persistence in `commands/review.md`
- Bench-persona severity inflation on clean artifacts — **measure with T021 first**
