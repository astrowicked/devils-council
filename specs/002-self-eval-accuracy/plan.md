# Implementation Plan: Self-Eval Accuracy

**Feature:** 002-self-eval-accuracy
**Milestone:** v1.10
**Spec:** `./spec.md` (rev 4)
**Constitution:** `.specify/memory/constitution.md`
**Baseline:** `benchmarks/v1.9.0/` + `benchmarks/v1.9.0/BASELINE-NOTES.md`
**Council reviews:** `./SYNTHESIS.md` (rev 2, 2026-09-17) and `./SYNTHESIS-rev3.md` (rev 3, 2026-09-17). Every change below cites the finding id that caused it.

## Technical context

The scorer is one file, `bin/dc-self-eval.py` (~340 lines, PyYAML only). It loads `benchmarks/MANIFEST.json`, finds the newest `.council/<ts>-<slug>/` run per corpus item by matching `artifact_path`, flattens every `*.md` scorecard's `findings[]` (tagging each with `_persona`), and runs `match_finding()` per golden rule. Output is a text report and an exit code.

Everything this plan touches is deterministic Python over files already on disk. The 187 findings in `benchmarks/v1.9.0/results/` are the fixture for every scorer change. **No phase in this plan spawns the council except Phase 4**, and Phase 4 is gated.

What exists and is kept: `load_scorecards()` (already `sorted()`), `check_not_expected()` (extended), `SEVERITY_ORDER`, `pin_baseline()` (source dir and filter fixed), the run-dir matcher.

What exists and is replaced: `match_finding()` → `finding_matches()` + `match_findings_one_to_one()` over sorted inputs; `print_results()` → the new outcome set `MATCH`, `SEVERITY_MISS`, `MISS` (+ near-miss lines), `PRECISION VIOLATION`, `SEVERITY VIOLATION`, `SEVERITY SHIFT` (non-gating), `unscored`.

**Before `match_finding()` is deleted**, its per-rule outcomes over the v1.9.0 pin with the unmigrated YAML are committed as `tests/fixtures/self-eval-replay/expected-v1/old-scorer-outcomes.json` (test-lead rev 3: documented-not-asserted). Pass (a) below diffs against that file.

## Design decisions

1. **The v1.9.0 pin is the test fixture; the council is never re-run to validate the scorer.**

2. **Normalisation stops at case, hyphen/underscore, and whitespace.** No stemming, no synonym table. Predictable beats clever; near-miss diagnosis (FR-05) shows the rule author what to widen.

3. **`match_fields` may reach `ask` but never `evidence`, and there is one rule for what a MISS becomes.** *(Rev 3 + rev 4: devils-advocate rev 3 "opposite policies".)* `evidence` is a verbatim quote of the artifact; a keyword there proves citation, not detection. The single policy: **a MISS becomes a golden-rule edit only when the persona's `claim` or `ask` contains a concept-equivalent phrase the rule author can quote; a keyword that appears only in `evidence` is a persona miss and stays MISS.** Under that rule `kill switch` and `contradict` are rule edits (`ask`), `restart` and `rollout` are persona misses. The Risks table below states this once.

4. **`SEVERITY_MISS` is a third outcome, not a flavour of MISS.**

5. **`severity_source` is required and `observed` needs provenance.** *(Rev 4: devils-advocate rev 3 "blanket observed".)* `seeded` = the fixture author planted the severity. `observed` = a named past run produced it, and the rule carries `provenance.observed_in: <pin>/<finding-id>`. The migration verifies each existing severity against `benchmarks/v1.5.2/results/`: if that pin has a finding at that severity for that rule, `observed` with the id; if not, the author decides `seeded` (and D-1 applies) or corrects the severity. `DC-03-01`'s `blocker` is checked this way, not assumed. D-1: seeded blocker under-called → BLOCK; observed → WARN. **The verdict's consumer** (product-manager rev 3): `scripts/test-self-eval.sh`'s exit code, which is a required CI step on this repo's PRs; `/devils-council:self-eval` prints the same verdict for a human. BLOCK fails the PR. **The rule author** is the repo owner; D-5 was decided by the repo owner on 2026-09-17.

6. **Precision is `not_expected`, scoped, and nothing else.** Unmatched findings are `unscored`, never penalised.

7. **Severity inflation on 01–04 gets a report line that moves, not a gate.** `SEVERITY SHIFT`: per item, blocker/major/minor/nit histogram of the current run vs the same item in the compared pin, over the persona-set intersection. Non-gating. **Compared against `benchmarks/v1.5.2/results/`, which already exists**, so it is built and asserted in Phase 1 with a real non-zero case — item 05 core-four: 0/14/5/0 vs 0/0/5/0 (staff-engineer rev 3 "compared pin arrives in Phase 3"; test-lead rev 3 "untested instrument").

8. **Strict persona by default; `persona_any` only with cited evidence.**

9. **Every widened rule reports its collateral matches** (`--collateral`), in the pin and over v1.5.2. **`--compare` scores both pins with the current rules** (devils-advocate rev 3); the fit-to-data caveat is exactly why the v1.5.2 collateral list exists.

10. **The replay gate has an independent anchor that covers every item, and its negative tests mutate the scorer.** *(Rev 4: sre rev 3 "03/05 only"; devils-advocate rev 3 "how did BASELINE-NOTES get its numbers"; test-lead rev 3 "mirror negative test".)* `expected-v1.9.0.known.json` is hand-written for **all five items** from the miss table in `BASELINE-NOTES.md`, whose provenance is a hand-read of each scorecard's `claim`/`ask`/`severity` fields against the golden keywords — no scorer involved; the method and the fields read are stated in the file's header. The negative tests are scorer mutations: (n1) `normalise()` stubbed to identity → gate must go red on `DC-01-03`; (n2) `match_fields` forced to `[claim, target]` → red on `kill switch` and `contradict`; (n3) `sorted()` removed from the matcher → red on the contested synthetic fixture (decision 12). The fixture-flip check is kept and labelled as a check of the diff step only.

11. **The gate cannot skip, and its expected count is independent of the MANIFEST under test.** *(Rev 4: test-lead rev 3 "tautological guard"; sre rev 3 "corpus_items bumps 5→8".)* `scripts/test-self-eval.sh` fails hard if the pin is absent and asserts the scored item count equals a **literal `5`** written next to a comment naming the v1.9.0 pin. Phase 4 updates that literal deliberately when it adds a second pin. Nothing in the assertion reads `benchmarks/MANIFEST.json`.

12. **One-to-one matching is order-independent, and the test that proves it has a contest.** *(Rev 4: test-lead rev 3 "vacuous invariance".)* Findings sorted by `(persona, file, index)`, rules by `flaw_id`. The shuffle test runs on a synthetic fixture where F1 and F2 both satisfy rule A and only F2 satisfies rule B; correct pairing A→F1, B→F2; asserted under both input orders; the docstring names `delete sorted()` as the mutation that turns it red.

13. **`--compare` never refuses on corpus; it compares the intersection and says so.** *(Rev 4: staff-engineer rev 3 + sre rev 3 — rev 3's corpus-mismatch refusal would have refused `--compare v1.9.0` from the Phase 4 fixtures pin, the same defect one phase later.)* Each pin records `corpus: {id: sha256}` — **derived at pin time from the run MANIFESTs' `artifact_path` + `sha256`**, never hand-maintained (staff-engineer rev 3 "hand-copies the item list"; devils-advocate rev 3 "id list, not a content digest"). `--compare` prints, first, the item-set delta (ids only in A, only in B, in both but with different sha) and the roster delta per shared item; then recall over shared items with identical sha, restricted to intersection-satisfiable rules; then each side's full recall, labelled. It refuses only when the shared set is empty. `schema_version` governs YAML parsing only and never blocks a comparison. `benchmarks/MANIFEST.json` keeps `version` (the plugin release string, already present) and gains `schema_version: 2`; `schema_changes` live in `benchmarks/EXPECTED-SCHEMA.md`, not in JSON.

14. **Legacy YAML is readable, by design.** *(Rev 4: staff-engineer rev 3 "one of those has to give".)* An `expected/*.yml` without `schema_version` (or with `schema_version: 1`) is read in **v1 mode**: strict `persona`, `match_fields: [claim, target]`, `severity_source` defaulted to `observed` with `provenance.observed_in: legacy`. This is what makes pass (a) possible and what makes "new scorer + old YAML" a defined state rather than a rollback hazard. A v2 file missing a required field fails with a named error carrying the `flaw_id`.

15. **Migration and scorer land in one phase; the two one-liners land alone first.** *(Rev 4: staff-engineer rev 3 + sre rev 3 rollback coupling.)* Phase 0 is only the two persona-availability fixes (test-lead `Write`, `dc-budget-plan.sh` field) plus their tests. Phase 1 lands the schema doc, the migrated YAML, and the scorer together, so "old scorer + v2 YAML" never exists on `main`. The revert set for Phase 1 is one commit range.

16. **06a and 06b, not one fixture.** 06a's no-op status is proven by an executable check committed beside the patch.

17. **Fix the instrument, then tune — and admit both persona-availability defects.** D-4 + D-5. The `dc-budget-plan.sh` fix adds one spawn to every code-diff review any user runs after v1.10 ships, outside the budget cap by design (junior-engineer's `always_invoke_on` bypasses the cap, D-06); the CHANGELOG entry says so (sre rev 3 "fleet delta"). The structural persona-validator rule changes the authoring contract for custom personas; `docs/AUTHORING.md` and the `create-persona` skill are updated in the same commit (product-manager rev 3).

## Council rev 3 — how the four contradictions were resolved

The rev 3 Chair surfaced four places where personas pulled in opposite directions. Each is decided here, not left as a tension.

| Contradiction | Sides | Resolution |
|---|---|---|
| Pass (a): delete it and its v1 fixture (staff-engineer-3df0d851) vs keep it with a committed old-scorer baseline (test-lead-64614c83, devils-advocate-b6fd0a26) | parser path for one test vs. no machine-readable anchor | **Keep.** v1 read mode (decision 14) is not a test-only parser path; it is the defined behaviour for any legacy `expected/*.yml`, which also closes the rollback window. The frozen `old-scorer-outcomes.json` (FR-26) gives the test its anchor. |
| `--compare`: refusal too strict (staff-engineer-9620c85b) vs too loose, ids aren't content (devils-advocate-39af3f78) | strict vs loose | **Both.** Decision 13 compares the intersection (never refuses on corpus growth) and keys identity on `{id: sha256}` (never compares different content under one id). Rules are the current set for both sides; the v1.5.2 collateral list is the check on fit-to-data inflation. |
| `severity_shift()`: cut or move to Phase 3 (staff-engineer-d434428e) vs build a fixture to prove it (test-lead-6152d549) | no consumer this milestone vs untested instrument | **Build it, in Phase 1, against the pin that already exists.** v1.5.2 is on disk, so the compared-pin input is available in Phase 1 and item 05's core-four histogram (0/14/5/0 vs 0/0/5/0) is a known non-zero assertion. Its consumer is the deferred severity-inflation work in "Not in this feature"; the instrument has to exist before that work can be measured, which is the point of decision 17. |
| BLOCK path: downgrade to a report line if nobody consumes it (product-manager-3bfde863) vs exercise it harder because DC-03-01 may be seeded (devils-advocate-64115d7e, test-lead-82f16d67) | decorative vs load-bearing | **Load-bearing, with a named consumer.** `scripts/test-self-eval.sh`'s exit code is a required CI step on this repo's PRs; BLOCK fails the PR (decision 5). DC-03-01's `blocker` is verified against v1.5.2 in migration (T020) rather than assumed `observed`; if it turns out `seeded`, D-1 applies and `known.json` records BLOCK for item 03. |

## Architecture / phases

**Phase 0 — Persona availability** *(standalone, ships first)*

- `bin/dc-budget-plan.sh:86`: `ARTIFACT_TYPE=$(jq -r '.detected_type // .artifact_type // ""' "$MANIFEST")`. Three-way test in `scripts/test-budget-cap.sh`: `detected_type: code-diff` → `junior-engineer` present; only `artifact_type: code-diff` → present; `detected_type: plan` → **absent** (test-lead rev 3 "missing negative case").
- `agents/test-lead.md`: `Write` added. `scripts/validate-personas.sh`: structural rule (`skills:` includes `scorecard-schema` ⇒ `tools:` includes `Write`) with a negative fixture that contains no prose cue. `docs/AUTHORING.md` + `skills/create-persona/SKILL.md` updated.
- `CHANGELOG.md`: names the fleet delta (one extra spawn per code-diff review, outside the cap).
- Deliverable: green persona validator, green budget-cap tests, one small PR.

**Phase 1 — Schema, migration, and scorer core (TDD)** (FR-01..FR-10, FR-13, FR-21..FR-23)

- **First commit: freeze the old scorer's outcomes.** Run `match_finding()` over the v1.9.0 pin with the unmigrated YAML; commit `tests/fixtures/self-eval-replay/expected-v1/old-scorer-outcomes.json` and a copy of the v1 YAML under `expected-v1/`.
- `benchmarks/EXPECTED-SCHEMA.md`: v2 fields, v1 read mode (decision 14), `schema_changes` section.
- Migrate `benchmarks/expected/01..05-*.yml`: `schema_version: 2`, `flaw_id`, `severity_source` with `provenance.observed_in` verified against v1.5.2 (decision 5), `persona_any` + evidence where justified, `match_fields: [claim, target, ask]` only for `DC-02-03` and `DC-02-04`, vocabulary widenings with a quoted claim each.
- `benchmarks/MANIFEST.json`: `schema_version: 2`.
- Tests first, then implement: `normalise()`, `finding_matches()` → `(text_match, severity_ok)`, sorted one-to-one, `diagnose_miss()`, `collateral_matches()`, `severity_shift()` against v1.5.2, extended `check_not_expected()`, v1 read mode, verdict + exit code, `--json` (with `pairings[]`), `--collateral`.
- **Pass (a) is a test**: new scorer over `expected-v1/` YAML diffed against `old-scorer-outcomes.json`; asserted delta is exactly `DC-01-03` → MATCH and `DC-03-01` → SEVERITY_MISS. Any other movement (including double-claim effects the old first-match-wins matcher may have hidden — devils-advocate rev 3) fails the test until it is explained and the expected delta updated in the same commit.
- **Pass (b) is a test**: new scorer over migrated YAML diffed against a committed `expected-v2-outcomes.json`; `restart` and `rollout` MISS with near-miss lines naming `evidence`.
- `SEVERITY SHIFT` asserted on item 05 vs v1.5.2 (non-zero, known); `--collateral` asserted on a synthetic fixture where a second persona matches a `persona_any` rule.
- Deliverable: green unit tests; both pass files committed; collateral list committed.

**Phase 2 — Replay gate, synthetic fixtures, CI** (FR-18, FR-19)

- Hand-write `expected-v1.9.0.known.json` for **all five items** from `BASELINE-NOTES.md` with the derivation method in its header, **before** generating `expected-v1.9.0.json`.
- `tests/fixtures/self-eval-synthetic/`: (i) seeded blocker matched at major → BLOCK, exit≠0; (ii) observed, same → WARN, exit 0; **(iii) seeded blocker matched at blocker → MATCH, no BLOCK, exit 0** (test-lead rev 3 "missing presence pair"); (iv) two pins with disjoint corpus → `--compare` refuses; (v) two pins sharing items with differing sha → delta line names them, recall over the identical-sha subset; (vi) same corpus, different rosters → roster delta first; (vii) contested pairing for the shuffle test; (viii) two pins with a known non-zero SHIFT.
- `tests/fixtures/self-eval-pin/`: synthetic results dir (2 corpus, 1 non-corpus, 1 non-`success` persona).
- `scripts/test-self-eval.sh`: unit tests → re-score pin `--json` → diff vs generated → diff vs `known.json` → **scorer-mutation negative tests n1/n2/n3** → fixture-flip (labelled diff-step check) → synthetic fixtures → literal item-count `5`. No skip path. `ci.yml` step.
- Deliverable: green CI on ubuntu + macos; each of n1/n2/n3 demonstrably red when its mutation is applied.

**Phase 3 — Pins, comparability, Claude Code command** (FR-14..FR-17)

- `pin_baseline(benchmarks_dir, version, results_dir, corpus)`: `results_dir` param; corpus-match filter; `skipped[]`; per-run `personas`; `corpus: {id: sha256}` derived from run MANIFESTs; `schema_version`.
- `--compare` per decision 13; unit-tested on fixtures (iv)/(v)/(vi).
- Re-pin v1.9.0 (results byte-identical) to populate `corpus` and `personas`.
- `commands/self-eval.md` for Claude Code; `CHANGELOG.md` v1.4.0 correction.
- Deliverable: `--compare v1.5.2` runs, leads with item-set and roster deltas; SC-5.

**Phase 4 — Fixtures 06a, 06b, 07** (FR-11, FR-12) *(gated)*

- Author fixtures + expected files; 06a's no-op proof executable.
- **Gate:** present fixtures, `dc-classify.sh`/`dc-budget-plan.sh` output per fixture, and the effective cap from `config.json`. Approver is the repo owner; approval recorded in each fixture's `provenance` with date. **One attempt per fixture**; a non-`success` persona is recorded, not re-run (ENGN-07). Ceiling = the configured `--cap-usd` (devils-advocate rev 3, sre rev 3).
- Run, score, pin `v1.10.0-fixtures`; extend `known.json`; bump the gate's literal count; `--compare v1.9.0` from the new pin prints the item-set delta and compares the five shared items.
- Deliverable: three baselined fixtures; a `seeded` row on disk outside the synthetic fixtures.

## Risks

| Risk | Mitigation |
|---|---|
| Rule migration is judgement | One policy (decision 3); `--collateral` in the pin and over v1.5.2; pass (b) is a committed diff, not prose. |
| Replay fixture becomes a rubber stamp | `known.json` covers all five items, hand-derived with method stated; scorer-mutation negative tests n1–n3. |
| Gate goes green having scored nothing | No skip path; literal item count independent of the MANIFEST under test. |
| Pairings differ across filesystems | Sorted inputs; contested-fixture shuffle test with `delete sorted()` as the named mutation. |
| A widened rule hides a real regression | Collateral lists; SC-1 split (spec). |
| Old scorer + v2 YAML on `main` | Cannot happen: migration and scorer land in one phase (decision 15); new scorer + old YAML is defined (decision 14). |
| Phase 4 grows the corpus and breaks comparison or the gate | `--compare` uses the intersection (decision 13); gate literal is bumped deliberately (decision 11). |
| Phase 4 live runs cost real money | Gated, recorded, one attempt per fixture, ceiling = configured cap. |
| `commands/self-eval.md` shell-inject blocks fail the pre-parser | Copy the OpenCode command's shapes; run the validator before commit. |

## Test strategy

- **Unit**: one per FR; the patch's four; contested shuffle; collateral; non-zero SHIFT; `pin_baseline` filter; `--compare` delta/refusal; three-way budget-plan; v1 read mode. Each docstring names the implementation change that breaks it.
- **Replay**: `old-scorer-outcomes.json` diff (pass a), `expected-v2-outcomes.json` diff (pass b), `known.json` diff (all five items), scorer-mutation negatives n1–n3, literal count.
- **Persona validator**: structural rule, negative fixture with no prose cue.
- **Command**: `claude plugin validate .` + shell-inject pre-parser in CI; SC-5 once.
- **Live** (Phase 4 only): three fixture runs, one attempt each, approved and recorded.
