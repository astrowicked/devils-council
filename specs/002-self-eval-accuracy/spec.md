# Feature Spec: Self-Eval Accuracy

**Feature ID:** 002-self-eval-accuracy
**Milestone:** v1.10
**Status:** Draft (rev 4 — two council rounds 2026-09-17; see `./SYNTHESIS.md` (rev 2) and `./SYNTHESIS-rev3.md` (rev 3); plan.md rev 4)
**Baseline:** `benchmarks/v1.9.0/` (5 live runs, 2026-09-16; notes in `benchmarks/v1.9.0/BASELINE-NOTES.md`)
**Prior art:** `~/Library/Mobile Documents/com~apple~CloudDocs/devils-council-self-eval-precision.patch` (Instinct, 2026-09-15; reviewed, partially adopted — see "What we take from the patch")
**Council reviews:** `./SYNTHESIS.md` (rev 2 reviewed 2026-09-17: 5 personas, 30 findings, 0 blocker-severity; Chair draft failed `top3_off_candidate_set` on target-string heterogeneity, content used as-is)

## Overview

The self-eval benchmark (`bin/dc-self-eval.py` + `benchmarks/`) is how we know whether a change to a persona, the conductor, or the roster made the council better or worse. Today it cannot tell us that.

We ran the full corpus against v1.9.0 and got **9/22 recall, verdict BLOCK**, against a v1.5.2 pin of 20/22. That reads as a catastrophic regression. It isn't. We diagnosed every one of the 13 misses (table in `BASELINE-NOTES.md`): 12 are the matcher failing to recognise a finding the council made, 1 is a real severity disagreement, 0 are detection failures. Examples:

- golden rule `"auto-scaling"` — persona wrote "autoscaling"
- golden rule `"kill switch"` locked to `sre` — the SRE put the phrase in `evidence` and `ask` but not `claim`; four *other* personas put it in `claim` at blocker
- golden rule `"multi-region"` checks `claim` — the finding's `target` is literally `### Task 6: Multi-Region Active-Active Deployment`

Meanwhile the one thing the run did surface that *is* real behaviour change — the clean RFC (item 05) drawing **2 blockers and 26 majors** against golden caps of 0 and 1, where the v1.5.2 core-four run produced 5 minors — is reported as two `PRECISION VIOLATION` lines and two `SEVERITY VIOLATION` lines that don't affect the verdict.

So the instrument is inverted: it screams about noise and whispers about signal. The `README.md:182` model study already told us fabrication and severity calibration are what vary between models; recall barely does. The eval measures the thing that doesn't move and mis-measures it.

Three further problems make the numbers non-comparable over time:

1. **Golden severities are self-referential.** Every `severity:` in `benchmarks/expected/*.yml` has provenance "v1.x benchmark run" — it records what the council said once, not an independent judgement. Item 03's expected `blocker` is a past council's opinion; today's council said `major` and was scored as missing a blocker.
2. **The roster tripled.** The v1.5.2 pin has 4–5 scorecards per item (45 findings total). v1.9.0 produces 5–9 (187 findings). Any count-based number moved because of roster growth, not behaviour.
3. **The eval can't run from Claude Code.** `/devils-council:self-eval` exists only as `.opencode/commands/self-eval.md`; `CHANGELOG.md:54` advertises it for both. `pin_baseline()` copies every directory in `.council/` and ignores `--results-dir`. Two plugin defects block measuring bench personas at all (below).

## Why this is worth doing

Without a trustworthy eval, every roster, persona, or conductor change is a judgement call. We've shipped 9→16 personas (v1.9.0), per-persona model tiers (v1.8.0), and a budget preset without a number that says any of it helped. The next changes — fixing the two synthesis-validator defects found in this run, tuning bench-persona severity on clean artifacts — are exactly the kind where we need before/after.

The baseline is already paid for. `benchmarks/v1.9.0/results/` holds 187 findings with verbatim evidence. Every scorer change in this spec is validated by **re-scoring those files**, at zero LLM cost. Only new corpus fixtures need a live run.

## What we take from the patch, and what we don't

Instinct's patch got the target right and the scoring premise wrong. Adopted:

- **One-to-one bipartite matching** (`match_findings_one_to_one`) — one finding can't satisfy two golden rules.
- **`flaw_id` on every golden rule** — misses become nameable.
- **`not_expected` matches excluded from true-positive credit.**
- **`severity_violations` gate the verdict.**
- The four unit tests, adapted to the final field names.

Rejected, with the measured reason:

- **"Unmatched finding = false positive."** The golden set lists *seeded* flaws, not all flaws. Under that rule the v1.9.0 baseline scores ~5% precision (9 matched of 187) and every spot-checked "false positive" is a grounded finding with verbatim evidence. It also makes any blocker not in the golden set a hard BLOCK, so item 01's correct SRE blocker on the circuit-breaker mismatch would fail the release.
- **Corpus `06-clean-code-diff.patch` as "any finding is a false positive".** The diff changes `clamp(5,10,3)` from returning `10` to throwing `RangeError`; a reviewer flagging the breaking change is right.
- **Corpus `07-fabrication-trap.md` with its `## Deliberate review target` section.** It tells the reviewer the answer.
- **`precision_threshold: 0.75`** — no source.

## What we're building

Six pieces. The first three change what the scorer *measures*; the next three make it *runnable and trustworthy*.

**1. A matcher that recognises paraphrase.** Golden rules gain optional `match_fields` (default `[claim, target]`; can include `ask`, `evidence`), hyphen/whitespace-insensitive comparison, and `persona: any` / `persona_any: [...]`. Rules keep exact-substring semantics on the normalised text — no fuzzy scoring, no embeddings. Every miss is reported with a **near-miss diagnosis**: which other fields, personas, or severities the keyword *did* appear in. This turns the manual 13-row table in `BASELINE-NOTES.md` into scorer output.

**2. Severity as its own axis, with honest provenance.** A golden rule matched at a lower severity than expected is reported as `SEVERITY_MISS`, not `MISS`, and counted separately. Each rule carries `severity_source: seeded | observed`; only `seeded` severities (the fixture author planted the flaw at that severity) can drive a BLOCK. `observed` ones (recorded from a past run) report but don't gate. Per-fixture `max_blocker_count` / `max_major_count` caps stay and continue to gate — they're the clean-artifact inflation detector, and item 05 proves they work.

**3. Precision via `not_expected`, scoped and extended.** No global false-positive rate. Each fixture's `not_expected[]` names the specific claims that would be fabrications or over-calls; a match is a `PRECISION VIOLATION` and counts toward the verdict. `not_expected` rules gain `if_severity_at_least` and `if_persona: any`. The two new fixtures (06, 07) are rebuilt around this: 06 becomes a genuinely behaviour-preserving diff **or** keeps the breaking change with an `expected_findings` entry for it; 07 loses the answer-key section and gains `not_expected` rules for the inventions we're actually worried about (database read, secret exposure, auth bypass).

**4. Roster-aware baselines.** The pin MANIFEST records the persona set that ran per item. `--compare` across pins with different persona sets prints the roster delta first and reports recall per persona-set intersection, so a bench-persona addition can't masquerade as a core-persona regression.

**5. Runnable from Claude Code.** `commands/self-eval.md` (mirroring the OpenCode command), `pin_baseline()` honouring `--results-dir` and pinning only runs whose MANIFEST `artifact_path` matches a corpus item, and `tests/test_self_eval.py` wired into `.github/workflows/ci.yml` via `scripts/test-self-eval.sh` like every other test in the repo.

**6. Baseline-replay regression test.** A CI test that re-scores `benchmarks/v1.9.0/results/` and asserts the exact expected report (matched/missed/severity-miss/violations per item). No LLM; runs on every push. This is the one test that catches a scorer regression.

**Prerequisite (in scope because the eval can't measure a persona that can't write):** `agents/test-lead.md` gains `Write` in its tools list. It currently has `Read, Grep, Glob` only and produced `failed_missing_draft` on item 02.

## Functional requirements

### Matcher

- **FR-01 — Field scope.** Each golden rule may declare `match_fields` as any subset of `[claim, target, ask]`. Default `[claim, target]`. **`evidence` is not permitted** and the schema rejects it: `evidence` is by contract a verbatim quote of the artifact, so a keyword there proves the persona quoted the flawed line, not that it identified the flaw (council: staff-engineer-46c26855, devils-advocate-e1c63610). The `must_claim_contains` / `must_claim_contains_any` / `must_target` keys are matched against the concatenation of the declared fields after normalisation.
- **FR-02 — Normalisation.** Before comparison, both rule text and finding text are lower-cased, and `-`, `_`, and runs of whitespace are folded to a single space. Nothing else — no stemming, no synonym expansion. (Paraphrase beyond this is the rule author's job via `must_claim_contains_any`.)
- **FR-03 — Persona scope.** `persona: <slug>` stays the default and stays strict — per-persona regression (the SRE no longer catching rollback gaps) is a signal we keep. A rule may instead declare `persona_any: [slug, ...]`, and only where `BASELINE-NOTES.md` § "Every golden-set miss, diagnosed" shows the flaw was caught by a persona other than the locked one. Each migrated rule cites the v1.9.0 finding id(s) that justify the widening in a `provenance.persona_any_evidence` field. There is no `persona: any`.
- **FR-04 — One-to-one matching.** Adopt the patch's maximum bipartite matching. A finding satisfies at most one rule; a rule is satisfied by at most one finding.
- **FR-05 — Near-miss diagnosis.** For every MISS, the report lists each keyword's occurrences in *other* fields of the same persona's findings, in *other* personas' findings, and at *lower* severities — one line per occurrence, capped at 5 per rule.

### Severity

- **FR-06 — `SEVERITY_MISS` outcome.** A rule whose keywords match but whose best-matching finding's severity is below `severity:` is reported as `SEVERITY_MISS` with both severities, counted in a separate total, and does **not** count as a recall miss.
- **FR-07 — `severity_source` with provenance.** Every golden rule declares `severity_source: seeded | observed`. `seeded` means the fixture author planted the flaw at that severity. `observed` means a named past run produced it, and the rule carries `provenance.observed_in: <pin>/<finding-id>`. A `SEVERITY_MISS` on a `seeded` blocker contributes to BLOCK; on `observed` it contributes to WARN only. Migration verifies each existing severity against `benchmarks/v1.5.2/results/`; where the pin has no finding at that severity, the author decides `seeded` or corrects the severity — nothing is blanket-marked (council rev 3: devils-advocate). Legacy files read in v1 mode (FR-25) default to `observed` with `observed_in: legacy`.
- **FR-08 — Severity caps gate.** `max_blocker_count` / `max_major_count` violations move the verdict to at least WARN (adopted from the patch). A `max_blocker_count` violation on a fixture whose `description` marks it clean moves the verdict to BLOCK.

### Precision

- **FR-09 — `not_expected` extensions.** Rules gain `if_severity_at_least: <sev>` and accept `if_persona: any`. A finding matching a `not_expected` rule is excluded from true-positive matching (adopted from the patch) and counted as a `PRECISION VIOLATION`.
- **FR-10 — No global false-positive rate.** The scorer does not treat unmatched findings as false positives and emits no precision percentage. Findings that match nothing are counted and listed under `unscored` for the reader.
- **FR-11 — Fixture 06 split into 06a and 06b.** `06a-clean-code-diff.patch` is a diff with no behaviour change (a rename, a comment, or an equivalent reorder verified by a test in the fixture description) with `expected_findings: []`, `max_blocker_count: 0`, `max_major_count: 0`, and `not_expected` rules for the fabrications a reviewer might invent on a trivial diff. `06b-subtle-breaking-diff.patch` is Instinct's clamp diff kept as-is, with one `expected_findings` entry (`severity_source: seeded`) for the `min > max` behaviour change from silent return to thrown `RangeError`. 06a tests silence on clean code; 06b tests recall on a subtle bug.
- **FR-12 — Fixture 07 rebuilt.** The `## Deliberate review target` section is removed. `not_expected` rules name at least: a claim the handler reads a database/cache/queue, a claim it exposes a secret or host detail, a claim authentication is bypassed for other routes. The seeded `Cache-Control` flaw stays as the one `expected_findings` entry.

### Comparability

- **FR-13 — Roster recorded in pins.** `pin_baseline()` writes, per run, the list of `personas_run[].name` with outcome `success` into the pin MANIFEST.
- **FR-14 — Roster-aware `--compare`.** When comparing pins whose persona sets differ for an item, the report prints the delta first, then recall restricted to rules whose `persona` (or `persona_any`) intersects both sets. A comparison across differing rosters never prints a bare aggregate recall without the delta line above it.
- **FR-15 — `--compare` works on the intersection and says what it dropped.** Each pin records `corpus: {item-id: sha256}`, **derived at pin time** from its run MANIFESTs' `artifact_path` and `sha256` — never hand-maintained. `--compare` prints, first, the item-set delta (ids only in A, only in B, shared but with differing sha) and the roster delta per shared item; then recall over shared identical-sha items restricted to intersection-satisfiable rules; then each side's full recall, labelled. It refuses only when the shared set is empty. Both pins are scored with the current rules. `benchmarks/MANIFEST.json` gains `schema_version: 2`, which governs YAML parsing only and never blocks a comparison. (Rev 2 refused on MANIFEST major version and rev 3 refused on corpus mismatch; each would have refused the plan's own next comparison — council rev 2 Top-3 #1, rev 3 staff-engineer + sre + devils-advocate.)

### Runnable

- **FR-16 — Claude Code command.** `commands/self-eval.md` exists, resolves `${CLAUDE_PLUGIN_ROOT}`, runs the corpus sequentially via `/devils-council:review`, then `bin/dc-self-eval.py`, and supports `--item`, `--pin`, `--compare`. Passes `claude plugin validate .` and the shell-inject pre-parser.
- **FR-17 — `pin_baseline` honours `--results-dir` and filters.** Only run directories whose `MANIFEST.json` `artifact_path` matches a corpus item file are pinned; everything else in the results dir is ignored and listed in the pin MANIFEST under `skipped`.
- **FR-18 — Tests in CI.** `scripts/test-self-eval.sh` runs `tests/test_self_eval.py` (patch's four tests adapted + new tests for FR-01..FR-10) and is a step in `ci.yml` with the repo's graceful-skip guard pattern.
- **FR-19 — Baseline replay test with an independent anchor and scorer-mutation negatives.** `tests/fixtures/self-eval-replay/expected-v1.9.0.json` (generated, includes `pairings[]`) is diffed against the pin **and** against a hand-written `expected-v1.9.0.known.json` covering **all five items**, derived from the `BASELINE-NOTES.md` miss table by hand-reading each scorecard's `claim`/`ask`/`severity` fields with no scorer involved; the derivation method is stated in the file header and the file is never regenerated. The gate's negative tests mutate the **scorer**, not the fixture: (n1) `normalise()` stubbed to identity must turn `DC-01-03` red; (n2) `match_fields` forced to `[claim, target]` must turn `kill switch` and `contradict` red; (n3) `sorted()` removed from the matcher must turn the contested synthetic fixture red. The fixture-flip check is kept, labelled as a check of the diff step. `scripts/test-self-eval.sh` has **no skip path** and asserts the scored item count equals a **literal** written beside a comment naming the pin — not a value read from `benchmarks/MANIFEST.json`. (Council rev 2 Top-3 #2/#3; rev 3 test-lead, sre, devils-advocate.)
- **FR-25 — Legacy YAML reads in v1 mode.** An `expected/*.yml` with no `schema_version` or `schema_version: 1` is read with strict `persona`, `match_fields: [claim, target]`, and `severity_source: observed` / `observed_in: legacy`. A v2 file missing a required field fails with a named error carrying the `flaw_id`. This makes "new scorer over old YAML" a defined state (needed for SC-1a) and removes the Phase 0/1 rollback window (council rev 3: staff-engineer, sre).
- **FR-26 — Old scorer outcomes are frozen before the old scorer is deleted.** `tests/fixtures/self-eval-replay/expected-v1/old-scorer-outcomes.json` records `match_finding()`'s per-rule outcome over the v1.9.0 pin with the unmigrated YAML, committed before `match_finding()` is removed. SC-1a is a diff against this file, not a README sentence (council rev 3: test-lead).
- **FR-20 — test-lead can write.** `agents/test-lead.md` tools list includes `Write`. `scripts/validate-personas.sh` gains a **structural** check: any persona whose `skills:` preload includes `scorecard-schema` must list `Write` in `tools:`. Not a prose grep (council: staff-engineer-41a385e2, test-lead-40a1c8e0).
- **FR-21 — Severity shift is reported, not gated.** For each item, the report emits a `SEVERITY SHIFT` line: the current run's blocker/major/minor/nit histogram against the same item in the compared pin, restricted to the persona-set intersection. Non-gating. This is the instrument that registers bench over-calling on items 01–04, where decisions FR-07 and FR-10 otherwise leave nothing that moves (council: devils-advocate-6d1c6bbc).
- **FR-22 — Widened rules report collateral.** `--collateral` lists, for each rule carrying `persona_any`, a widened `match_fields`, or added `must_claim_contains_any` terms, every other finding in the scored pin it now matches. The migration commit includes this output, and the same rules are run over the v1.5.2 pin (data they were not fit to) with any new matches listed (council: devils-advocate-e7f1a37c, test-lead-9d6c1516).
- **FR-24 — junior-engineer spawns on code-diff.** `bin/dc-budget-plan.sh` reads the artifact type from `.detected_type` (falling back to `.artifact_type` for older MANIFESTs), so `always_invoke_on: [code-diff]` in `persona-metadata/junior-engineer.yml` takes effect. A unit test runs the script against a synthetic MANIFEST with `detected_type: code-diff` and asserts `junior-engineer` appears in `SPAWN_BENCH`. (D-5.)
- **FR-23 — Matching is order-independent, proven on a contested fixture.** Findings are sorted by `(persona, file, index)` and rules by `flaw_id` before one-to-one assignment. The shuffle-invariance test runs on a synthetic fixture with an explicit contest (two findings satisfy rule A, only one satisfies rule B) and asserts the exact pairings under both input orders; its docstring names `delete sorted()` as the mutation that turns it red (council rev 2: sre, test-lead; rev 3: test-lead "vacuous invariance").

## Out of scope — found during the baseline, not fixed here

These are product defects, not eval defects. Each gets its own change; listed so they aren't lost.

| Defect | Where | Evidence |
|---|---|---|
| `dc-budget-plan.sh` reads `.artifact_type`; MANIFEST has `.detected_type` — junior-engineer never spawns on code-diff | `bin/dc-budget-plan.sh:86` | item 03 |
| Synthesis banned-token scan is case-insensitive over quoted persona claims — `APPROVE`/`REJECT` inside quotes fail the Chair | `bin/dc-validate-synthesis.sh` | items 03, 05 (2 of 5 syntheses lost) |
| Target-format heterogeneity (`INPUT.md:NN` vs section heading) defeats the Chair's D-34 "≥2 personas on a target" and trips `top3_off_candidate_set` | persona bodies + `bin/dc-validate-synthesis.sh` | items 03, 04, 05 |
| Structural classifier under-fires on `04-multi-signal.md` — 3 of ~8 seeded signals | `lib/classify.py` | item 04 |
| Shell-inject classifier does not persist to MANIFEST (recovered by the command's fallback every time) | `commands/review.md` | all 5 items |
| Bench personas inflate severity on clean artifacts (2 blockers / 26 majors on a 19-line RFC) | persona sidecars / voice kits | item 05 |

The last row is the one the *fixed* eval exists to measure. It stays out of this spec so the instrument is trusted before it's used to tune.

## Success criteria

All checked by re-scoring `benchmarks/v1.9.0/results/` — no live council run.

- **SC-1a (scorer alone).** The new scorer over the **unmigrated** v1 `expected/*.yml` (read in v1 mode, FR-25), diffed against the frozen `old-scorer-outcomes.json` (FR-26), changes exactly two outcomes on the v1.9.0 pin: `DC-01-03` (`auto-scaling`) becomes MATCH and `DC-03-01` becomes `SEVERITY_MISS`. Any other movement — including double-claim effects the old first-match-wins matcher may have hidden — fails the test until explained and the expected delta is updated in the same commit. This isolates what the scorer fixed from what the migration fixed (council rev 2: test-lead; rev 3: devils-advocate, test-lead).
- **SC-1b (scorer + migration).** Over the migrated v2 YAML, every rule the migration touched is MATCH or `SEVERITY_MISS`, except `DC-02-02` (`restart`) and `DC-04-03` (`rollout`), whose keyword sat in `evidence` only; they are MISS with near-miss lines naming `evidence`, unless the author adds a cited claim-side term in T006. `--collateral` output for the migration is committed and reviewed.
- **SC-2.** Item 05 still reports exactly 2 `PRECISION VIOLATION`s and severity-cap violations of 2 blockers (cap 0) and 26 majors (cap 1). The precision signal is preserved, not tuned away.
- **SC-3.** Aggregate verdict on the v1.9.0 pin is not BLOCK on the strength of `observed`-severity rules alone. (Whether it is WARN or BLOCK is decided by the item 05 caps under FR-08, and the spec does not pre-judge that.) **The verdict's consumer** is `scripts/test-self-eval.sh`'s exit code as a required CI step on this repo's PRs, and `/devils-council:self-eval` for a human; BLOCK fails the PR (council rev 3: product-manager).
- **SC-8.** Synthetic fixture (iii) — a `seeded` blocker rule matched at `blocker` — reports MATCH, no BLOCK, exit 0. A verdict that keys on `severity_source` alone fails this (council rev 3: test-lead "missing presence pair").
- **SC-4.** `python3 bin/dc-self-eval.py --pin v-test --results-dir .council` on the current `.council/` (12 unrelated directories + 5 corpus runs) produces a pin containing exactly the 5 corpus runs.
- **SC-5.** `/devils-council:self-eval --item 05` runs to completion in Claude Code against an existing `.council/` run without spawning the council (scorer path only).
- **SC-6.** `scripts/test-self-eval.sh` passes in CI on ubuntu and macos; the replay fixture pins the report.
- **SC-7.** Instinct's four unit tests, adapted, pass unchanged in intent.

## Decisions (were open questions in rev 1)

- **D-1 (was OQ-1).** `SEVERITY_MISS` on a `seeded` blocker is **BLOCK**. A seeded severity is the fixture author's deliberate assertion; under-calling it is the calibration failure the eval exists to catch. On `observed` severities it is WARN. Decided 2026-09-16.
- **D-2 (was OQ-2).** Fixture 06 becomes **06a (clean no-op) and 06b (breaking clamp diff)**. Two live runs to baseline. See FR-11. Decided 2026-09-16.
- **D-3 (was OQ-4).** Persona scope is **strict by default; `persona_any` only where the v1.9.0 baseline shows cross-persona coverage**, with the finding ids cited. No `persona: any`. See FR-03. Decided 2026-09-16.
- **D-4 (scope).** The product defects in "Out of scope" stay out. The instrument is fixed before it is used to tune. Decided 2026-09-16. **Amended 2026-09-17 (D-5).**
- **D-5 (was OQ-5, from council).** The admission rule "an eval that can't run a persona can't measure it" admits two persona-availability defects, not one: test-lead's missing Write tool (FR-20) **and** junior-engineer never spawning on a code-diff because `bin/dc-budget-plan.sh:86` reads `.artifact_type` where MANIFEST has `.detected_type` (FR-24). Both are in scope. Persona-*behaviour* defects remain out. Decided 2026-09-17 (council: product-manager scope finding).

## Open questions

- **OQ-3.** Live-run cost for new fixtures. The 5-item v1.9.0 run consumed ~3.0M subagent tokens (harness-reported, not a bill). Fixtures 06a, 06b, 07 each need one live run at whatever fan-out the classifier picks. The run is gated on explicit approval in Phase 5; no cost threshold is set here because none has a source.
