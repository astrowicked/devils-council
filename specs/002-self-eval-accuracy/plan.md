# Implementation Plan: Self-Eval Accuracy

**Feature:** 002-self-eval-accuracy
**Milestone:** v1.10
**Spec:** `./spec.md` (rev 3)
**Constitution:** `.specify/memory/constitution.md`
**Baseline:** `benchmarks/v1.9.0/` + `benchmarks/v1.9.0/BASELINE-NOTES.md`
**Council review:** `./SYNTHESIS.md` (rev 2 reviewed 2026-09-17; Top-3 + agreements addressed below, each change cites its finding id)

## Technical context

The scorer is one file, `bin/dc-self-eval.py` (~340 lines, PyYAML only). It loads `benchmarks/MANIFEST.json`, finds the newest `.council/<ts>-<slug>/` run per corpus item by matching `artifact_path`, flattens every `*.md` scorecard's `findings[]` (tagging each with `_persona`), and runs `match_finding()` per golden rule. Output is a text report and an exit code.

Everything this plan touches is deterministic Python over files already on disk. The 187 findings in `benchmarks/v1.9.0/results/` are the fixture for every scorer change. **No phase in this plan spawns the council except Phase 5**, and Phase 5 is gated.

What exists and is kept:

- `load_scorecards()` — frontmatter parse, skips `INPUT.md`/`SYNTHESIS.md`/`MANIFEST*`. Already `sorted()`; `.txt` sidecars are ignored.
- `check_not_expected()` — the scoped false-positive mechanism. Extended, not replaced.
- `SEVERITY_ORDER` and the severity-floor comparison — kept, but its miss path now produces `SEVERITY_MISS`.
- `pin_baseline()` — shape kept; source dir and filter fixed.
- The run-dir matcher (`item["file"].replace("corpus/","") in artifact or f'-{item["id"]}-' in run.name`) — kept.

What exists and is replaced:

- `match_finding()` (first-match-wins, `claim`+`target` only, exact substring) → `finding_matches()` + `match_findings_one_to_one()` from the patch, extended with normalisation, `match_fields`, `persona_any`, a severity-aware return, and **deterministic input ordering** (sre-1c6db6d5's sibling finding, test-lead order-dependence).
- `print_results()` — rewritten around the new outcome set: `MATCH`, `SEVERITY_MISS`, `MISS` (with near-miss lines), `PRECISION VIOLATION`, `SEVERITY VIOLATION`, `SEVERITY SHIFT` (non-gating, new), `unscored`.

Adjacent files:

- `benchmarks/expected/*.yml` — schema gains `flaw_id`, `severity_source`, `match_fields`, `persona_any`, `provenance.persona_any_evidence`; `not_expected[]` gains `if_severity_at_least`, `if_persona: any`.
- `benchmarks/MANIFEST.json` — gains `schema_version: 2` and `corpus_version` (the sorted corpus item-id list), replacing the single `version` string for comparability purposes (Top-3 #1).
- `.opencode/commands/self-eval.md` — the model for the new `commands/self-eval.md`.
- `tests/test_self_eval.py` (from the patch) — adapted; `tests/fixtures/self-eval-replay/`, `tests/fixtures/self-eval-pin/`, `tests/fixtures/self-eval-synthetic/` new.
- `scripts/test-self-eval.sh` — new, follows `scripts/test-*.sh` conventions **except it has no graceful-skip** (Top-3 #2); step added to `.github/workflows/ci.yml`.
- `agents/test-lead.md` — `tools:` gains `Write`. `scripts/validate-personas.sh` gains a **structural** check (test-lead-detector-matched-prose).

## Design decisions

1. **The v1.9.0 pin is the test fixture; the council is never re-run to validate the scorer.** 187 findings with verbatim evidence, on disk, immutable. Every FR in the spec is checked by re-scoring them.

2. **Normalisation stops at case, hyphen/underscore, and whitespace.** No stemming, no synonym table, no fuzzy score. Of the 12 matcher-artifact misses, normalisation alone fixes `auto-scaling`/`autoscaling`; the rest are rule edits. A stemmer would match `restart`/`restarting`/`restarted` against unrelated claims with no way to see why. Predictable beats clever; the near-miss diagnosis (FR-05) exists so the rule author can see what to widen.

3. **`match_fields` may reach `ask` but never `evidence`.** *(Changed in rev 3 — staff-engineer + devils-advocate agreement.)* `evidence` is by contract a verbatim quote of the artifact, so a golden keyword landing there proves the persona quoted the flawed paragraph, not that it identified the flaw. Of the five field-scope misses in the baseline, `kill switch` and `contradict` also appear in `ask` and are recoverable; `restart` and `rollout` appear in `evidence` only and **stay as MISS** unless the rule author widens vocabulary with a cited claim. SC-1 is re-stated accordingly (spec rev 3).

4. **`SEVERITY_MISS` is a third outcome, not a flavour of MISS.** Item 03's only miss was a 24h token lifetime rated `major` where the golden set says `blocker`. Separate totals, separate verdict weight.

5. **`severity_source` decides whether a severity disagreement can BLOCK.** Every existing golden severity was recorded from a past run; those are `observed`. Only a severity the fixture author planted is `seeded`. D-1: seeded blocker under-called → BLOCK; observed → WARN. The field is required (staff-engineer-c95ed14f asked for optional-with-default; rejected because D-1 needs the author to have made the choice explicitly, and a default would let `seeded` rows appear by omission). The synthetic fixture pair in Phase 2 gives the BLOCK path a distinguishing row **this milestone**, not in gated Phase 5 (test-lead-559a7ab1).

6. **Precision is `not_expected`, scoped, and nothing else.** The patch's global "unmatched = FP" scores the baseline at ~5% precision. `not_expected` fired exactly right on item 05 and nowhere else. Unmatched findings are listed as `unscored`, never penalised.

7. **Severity inflation on 01–04 gets a report line that moves, not a gate.** *(New in rev 3 — devils-advocate-6d1c6bbc.)* Decisions 5 and 6 leave only item 05's caps able to register bench over-calling. The scorer now emits a per-item `SEVERITY SHIFT` line: the blocker/major/minor/nit histogram of the current run against the same item in the compared pin, per persona-set intersection. Non-gating. It is the instrument the "fix the instrument, then tune" argument depends on; without it the claim in decision 11 was unsupported.

8. **Strict persona by default; `persona_any` only with cited evidence.** D-3. Where the baseline shows a flaw caught by a non-locked persona, the migration widens that rule and records the finding ids.

9. **Every widened rule reports its collateral matches.** *(New in rev 3 — devils-advocate-73cc1c27's sibling, test-lead-fit-to-data.)* Citing the finding a widening was written from proves only that it catches that finding. Phase 1 adds `--collateral`: for each rule carrying `persona_any`, widened `match_fields`, or added `must_claim_contains_any` terms, list every *other* finding in the pin it now matches. The migration commit includes that list. Separately, the migrated rules are run over the **v1.5.2 pin** — data they were not fit to — and any rule that newly matches there is listed. SC-1 is split so the scorer's contribution and the migration's contribution are asserted separately (spec rev 3).

10. **The replay gate has an independent anchor and a negative test.** *(Changed in rev 3 — Top-3 #3.)* `expected-v1.9.0.json` is still generated from the scorer, but it is diffed against a **hand-written** `expected-v1.9.0.known.json` covering items 03 and 05 (the two with unambiguous ground truth in `BASELINE-NOTES.md`: `DC-03-01` is `SEVERITY_MISS`; item 05 has 2 precision violations, 2 blockers over cap 0, 26 majors over cap 1). The known file is never regenerated. The gate also carries its own negative test: a copy of the fixture with one `matched` flipped to `missed` must turn the gate red. Pairings (`flaw_id` → finding id) are recorded, not just counts, so a pairing swap is visible.

11. **The gate cannot skip.** *(Changed in rev 3 — Top-3 #2.)* `scripts/test-self-eval.sh` fails hard if `benchmarks/v1.9.0/results/` is absent, and asserts the scored item count equals `corpus_items` before diffing. The repo's graceful-skip convention is for tests whose subject may not exist yet; this gate's subject is committed.

12. **One-to-one matching is order-independent by construction.** *(New in rev 3 — SRE + Test Lead agreement.)* Findings sorted by `(persona, file, index)`, rules by `flaw_id`, before assignment. A shuffle-invariance test asserts the same MATCH count and the same pairings under reversed input order. Without this, "green on ubuntu + macos" could be two different greens.

13. **`--compare` refuses on corpus mismatch, not schema version.** *(Changed in rev 3 — Top-3 #1, four personas.)* Rev 2 had `--compare` refuse across MANIFEST major versions while Phase 3's deliverable was `--compare v1.5.2` after bumping to 2.0.0 — the refusal would have turned away the plan's only named comparison (product-manager-121467d6). Now: MANIFEST carries `schema_version` (governs how `expected/*.yml` is parsed) and `corpus_version` (the sorted item-id list). `--compare` reads each pin's own recorded `corpus_version` and refuses only when the item-id sets differ; it prints the roster delta first and recall over the intersection-satisfiable rule subset. v1.5.2 has the same five items as v1.9.0, so the comparison runs. The refusal path is tested with two synthetic pins whose corpus lists differ.

14. **06a and 06b, not one fixture.** D-2. 06a's no-op status is proven by an **executable check committed beside the patch** (apply to a scratch copy, assert byte-identical build output or AST-equal touched files), not a prose note (test-lead-unverified-fixture). If no such check can be written, the diff is not a clean fixture.

15. **Fix the instrument, then tune — and admit both persona-availability defects.** D-4 + D-5. The product defects found in the baseline stay out of scope except the two that stop a persona from running at all: test-lead's missing Write tool and junior-engineer's `dc-budget-plan.sh:86` `.artifact_type`→`.detected_type` one-liner (product-manager scope finding; decided 2026-09-17). Persona-*behaviour* defects (severity inflation, target format, banned-token scan) stay out so the instrument is trusted before it is used to tune them.

## Architecture / phases

**Phase 0 — Schema and prerequisites** *(gates Phase 1)*

- `benchmarks/EXPECTED-SCHEMA.md` (new): v2 golden-rule fields; `match_fields` vocabulary is `[claim, target, ask]` — `evidence` is rejected by the schema (decision 3).
- Migrate `benchmarks/expected/01..05-*.yml`: `flaw_id`, `severity_source: observed`, `persona_any` + evidence where the baseline justifies, `match_fields: [claim, target, ask]` only where the keyword landed in `ask`, vocabulary widenings with a quoted v1.9.0 claim each.
- `benchmarks/MANIFEST.json`: `schema_version: 2`, `corpus_version: ["01","02","03","04","05"]`, `schema_changes[]`; the old `version` string kept for humans.
- `bin/dc-budget-plan.sh:86`: read `.detected_type // .artifact_type`; unit test with a synthetic `detected_type: code-diff` MANIFEST asserts `junior-engineer` in `SPAWN_BENCH` (FR-24, D-5).
- `agents/test-lead.md`: add `Write`. `scripts/validate-personas.sh`: **structural** rule — any `agents/*.md` whose `skills:` preload includes `scorecard-schema` must list `Write` in `tools:`. Negative fixture: `scorecard-schema` preloaded, no `Write`, and no "write your scorecard" phrase anywhere in the body.
- Deliverable: schema doc, migrated YAML, green `validate-personas.sh` with the negative fixture red.

**Phase 1 — Scorer core (TDD)** (FR-01..FR-10, FR-21)

- Tests first (`tests/test_self_eval.py`): the patch's four adapted; one per FR; **plus** shuffle-invariance (decision 12), `--collateral` output (decision 9), `SEVERITY SHIFT` line (decision 7), and every absence assertion paired with a presence assertion (test-lead-absence-only: the `unscored` line and per-item MATCH count must appear).
- Implement: `normalise()`, `finding_matches()` → `(text_match, severity_ok)`, `match_findings_one_to_one()` over sorted inputs, `diagnose_miss()`, `collateral_matches()`, `severity_shift()`, extended `check_not_expected()`, new `evaluate_corpus_item()` shape, rewritten `print_results()` and verdict, `--json`, `--collateral`.
- Verify against the pin in **two passes** (decision 9): (a) new scorer over the **unmigrated** v1 YAML (kept under `tests/fixtures/self-eval-replay/expected-v1/`) — exactly `DC-01-03` (`auto-scaling`) flips to MATCH and `DC-03-01` becomes `SEVERITY_MISS`, nothing else moves; (b) new scorer over migrated v2 YAML — every rule the migration touched is MATCH or SEVERITY_MISS, and `restart`/`rollout` are reported MISS with near-miss lines naming `evidence`. Then migrated rules over the v1.5.2 pin; collateral list committed.
- Deliverable: green unit tests; both passes recorded in `tests/fixtures/self-eval-replay/README.md`.

**Phase 2 — Replay gate, synthetic verdict fixtures, CI** (FR-18, FR-19)

- Hand-write `expected-v1.9.0.known.json` (items 03 and 05, from `BASELINE-NOTES.md`) **before** generating `expected-v1.9.0.json` with `--json`.
- `tests/fixtures/self-eval-synthetic/`: (i) one `seeded` blocker rule + one scorecard whose matching finding is `major` → report says BLOCK, exit non-zero; (ii) same with `observed` → WARN, exit 0; (iii) two pins with differing `corpus_version` → `--compare` refuses; (iv) same corpus, different rosters → delta line printed first.
- `tests/fixtures/self-eval-pin/`: synthetic results dir of 4 run dirs (2 corpus matches, 1 non-corpus, 1 with a non-`success` persona) for `pin_baseline()` (test-lead-missing-test).
- `scripts/test-self-eval.sh`: unit tests → re-score pin with `--json` → diff vs generated fixture → diff vs `known.json` → negative test (flipped fixture must fail) → synthetic fixtures. **No skip path**; asserts item count == `corpus_items`. `.github/workflows/ci.yml` step.
- Deliverable: green CI on ubuntu + macos; the negative test demonstrably red when the flip is applied.

**Phase 3 — Pins and comparability** (FR-13..FR-17)

- `pin_baseline(benchmarks_dir, version, results_dir, corpus)`: read from `results_dir`; pin only dirs whose `MANIFEST.json.artifact_path` matches a corpus file; `skipped[]`; per-run `personas_run[].name` with `outcome == success`; record `schema_version` and `corpus_version`.
- `--compare VERSION`: per decision 13. Unit-tested on the synthetic pins from Phase 2, not on the live `.council/` (which grows with every review — the "17 dirs" figure in rev 2 was stale within the hour).
- Re-pin v1.9.0 to populate roster and version fields (results byte-identical).
- Deliverable: unit tests green; `--compare v1.5.2` runs and leads with the roster delta for every item; the live `.council/` pin is a demo, not the test.

**Phase 4 — Claude Code command** (FR-16)

- `commands/self-eval.md` modelled on `.opencode/commands/self-eval.md`; every shell-inject block passes `scripts/validate-shell-inject.sh`.
- Flags: `--item`, `--pin`, `--compare`, `--results-dir`, `--collateral`. Scorer-only path when runs exist.
- `CHANGELOG.md`: the v1.4.0 entry claimed a Claude Code self-eval command that only existed for OpenCode (product-manager-1190f16e). Correct the historical entry in place and name the gap in the v1.10 entry. No user report exists to cite; say so.
- Deliverable: SC-5.

**Phase 5 — Fixtures 06a, 06b, 07** (FR-11, FR-12) *(gated: live runs need explicit approval)*

- Author the three fixtures and their expected files per spec FR-11/FR-12; 06a's no-op proof is executable (decision 14).
- **Gate:** present the fixtures and their classifier output; the approver is the repo owner; approval is recorded as a line in the fixture's `provenance` block with the date. Cost stated as a fan-out count per fixture (from `bin/dc-classify.sh` + `dc-budget-plan.sh` dry output), not a token ratio (sre-cost, product-manager-approver).
- Run, score, pin as `v1.10.0-fixtures`, extend `known.json` with the seeded rows, update `MANIFEST.json` `corpus_version`.
- Deliverable: three baselined fixtures; `not_expected` exercised on 06a and 07; a `seeded` row exists on disk outside the synthetic fixtures.

## Risks

| Risk | Mitigation |
|---|---|
| Rule migration is judgement; a widened rule could hide a real regression | `--collateral` lists what else each widened rule matches, in the pin and in v1.5.2; SC-1 is split so the migration's effect is asserted separately from the scorer's (decision 9). |
| Replay fixture becomes a rubber stamp | Hand-written `known.json` is never regenerated; negative test proves the gate can go red (decision 10). |
| Gate goes green having scored nothing | No skip path; item-count assertion (decision 11). |
| One-to-one pairings differ across filesystems | Sorted inputs + shuffle-invariance test; pairings recorded (decision 12). |
| Normalisation still too weak; new fixtures produce vocabulary misses | Near-miss diagnosis makes each one a one-line, cited rule edit. Accepted. |
| `restart` and `rollout` stay MISS after dropping `evidence` from `match_fields` | Correct: those personas quoted the flaw and claimed something adjacent. If the author disagrees, the fix is a cited vocabulary widening, visible in `--collateral`. |
| `severity_source: observed` everywhere means no on-disk BLOCK path until Phase 5 | Synthetic fixture (i) exercises it in Phase 2 with exit-code assertion. |
| Phase 0 YAML lands before the scorer that reads it | Scorer reads `schema_version` and fails with a named error on mismatch, not a `KeyError` (sre-rollback-coupling). |
| Phase 5 live runs cost real money | Gated; approver and record named; cost stated as fan-out count. |
| `commands/self-eval.md` shell-inject blocks fail the pre-parser | Copy the OpenCode command's shapes; run the validator before commit. |

## Test strategy

- **Unit** (`tests/test_self_eval.py`): one per FR-01..FR-10 and FR-21, the patch's four, shuffle-invariance, collateral, severity-shift, `pin_baseline` filter, `--compare` refusal + delta. Each test's docstring names the implementation change that would break it.
- **Replay** (`scripts/test-self-eval.sh`): generated fixture diff + hand-written `known.json` diff + negative test + synthetic verdict/exit-code pairs. No skip path.
- **Persona validator**: structural `scorecard-schema` ⇒ `Write` rule with a negative fixture that contains no prose cue.
- **Command**: `claude plugin validate .` + shell-inject pre-parser in CI; SC-5 manual once.
- **Live** (Phase 5 only): three fixture runs, approved and recorded individually.
