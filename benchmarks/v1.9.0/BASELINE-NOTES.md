# v1.9.0 baseline — run notes

Date: 2026-09-16. Five corpus items, live council, one pass each.
Pinned by hand (see `pinned_manually` in `MANIFEST.json`).

## Run conditions

| Property | Value |
|---|---|
| Dev HEAD | `df1a901` (v1.9.0) |
| Executed plugin | `~/.claude/plugins/cache/devils-council/devils-council/1.8.0` @ `4ca855e` |
| 1.8.0 vs 1.9.0 review-path delta | two `--`→`—` normalizations in persona prose, one HTML comment in `commands/review.md`, one doc path in `skills/create-persona/SKILL.md`; `bin/` and `lib/` byte-identical |
| Persona model | `claude-fable-5-1` via the Agent tool (session default). Session model was toggled to Opus 5 and back between the item 04 fan-out and the item 04 compliance re-spawn; that one spawn's model was not independently verified |
| Scorer | `bin/dc-self-eval.py` @ `df1a901`, recall-only |
| Cache stats | nulls on every run; the harness does not surface `cache_creation_input_tokens` / `cache_read_input_tokens` to the conductor |
| `.council/responses.md` | one dismissal from 2026-04-23 (`staff-engineer-ce982fb6`); did not match any finding in these runs |
| Approx subagent tokens | ~3.0M total from harness-reported `subagent_tokens` (personas ~60–76k each, Chairs 79–124k, Haiku classifier ~34–37k). Not a billing figure |

## Deviations from faithful product behaviour

Recorded so nobody reads this pin as a clean-room run.

1. **Item 04 fan-out was interrupted by an org spend-limit HTTP 429** at ~12:14 MDT. 5 of 6 persona agents were killed on their return turn. 4 of them (sre, product-manager, devils-advocate, security-reviewer) had complete, schema-valid drafts on disk and were validated as-is. compliance-reviewer had no draft and was re-spawned once after the limit reset. staff-engineer was unaffected. ENGN-07's no-respawn rule is about persona failures; this was billing.
2. **Chair prompts for items 04 and 05 carried two hints not in `commands/review.md`**, added after item 03's synthesis failed: (a) paraphrase around "approve"/"approving" in quoted claims because the banned-token scan is case-insensitive over the whole draft; (b) each Top-3 target must be a single concept. Item 04 then passed. Item 05 still failed on `REJECT` (the hint named only "approve") and on composite FinOps targets. Items 01–03 used the command's prompt verbatim.
3. **test-lead on item 02** returned its scorecard inline because its agent definition has no Write tool. Per the command it was stubbed as `failed_missing_draft`. The returned content is preserved at `results/20260916T175659Z-02-contradiction-seed/test-lead-returned-inline.txt` (`.txt` so `load_scorecards()` does not ingest it).
4. **Haiku classifier** ran on items 01, 02, 05 (`needs_haiku=true`). Items 03 and 04 hit the structural classifier. The shell-inject classifier did not persist to MANIFEST on any run and was re-invoked explicitly each time (known timing issue, handled by the command's fallback).

## Per-item results

| Item | Personas | Findings (B/M/m/n) | Dropped | Synthesis | Recall | Notes |
|---|---|---|---|---|---|---|
| 01 over-engineering | 9 (4 core + 5 haiku bench) | 61 (6/48/7/0) | 0 | PASS, 7 contradictions | 2/6 | v1.5.2 pin: 4 personas, 14 findings, 4/6 |
| 02 contradiction-seed | 7 spawned, 6 produced | 29 (8/17/4/0) | 0 | PASS, 4 contradictions, 1 missing | 0/5 | test-lead `failed_missing_draft` |
| 03 security-diff | 5 (4 core + security) | 17 (0/10/5/2) | 0 | **FAIL** `banned_token APPROVE`, `top3_off_candidate_set` | 2/3 | junior-engineer did not spawn (see defect 2) |
| 04 multi-signal | 6 (4 core + security + compliance) | 40 (7/23/7/3) | 0 | PASS, 5 contradictions | 3/5 | 429 interruption; only 2 of ~8 seeded signals triggered bench |
| 05 clean-rfc | 9 (4 core + 5 haiku bench) | 40 (2/26/12/0) | 0 | **FAIL** `banned_token REJECT`, `top3_off_candidate_set` | 2/3 | golden caps 0 blockers / 1 major; got 2 / 26 |
| **Total** | | **187** (23/124/35/5) | **0** | **3/5 pass** | **9/22 (40.9%)** | verdict BLOCK |

v1.5.2 pin for comparison: 45 findings across 5 items, 20/22 recall, WARN.

## Every golden-set miss, diagnosed

13 misses. 12 are the matcher, 1 is a severity disagreement, 0 are detection failures.

| Item | Rule | What the council actually wrote | Axis |
|---|---|---|---|
| 01 | staff-engineer `"A/B testing"` @ Task 2 | "Nobody A/B **tests** a password-change email" | vocabulary (verb form) |
| 01 | staff-engineer `"multi-region"` | target is literally `### Task 6: Multi-Region Active-Active Deployment`; claim says "second region" | field scope (rule checks claim, not target) |
| 01 | sre `"auto-scaling"` @ Risks | "**autoscaling** consumers past that number" | vocabulary (hyphen) |
| 01 | sre `circular\|hand-wave\|undefended\|restate\|hope` @ Risks | "Every mitigation names a component instead of an action" | vocabulary (concept, none of 5 words) |
| 02 | staff-engineer `"speculative"` | "permanent all-tenant behaviour for a one-off demo" | vocabulary |
| 02 | sre `"restart"` (blocker) | in `evidence` (verbatim quote), not `claim` | field scope |
| 02 | sre `"kill switch"` | in `evidence` + `ask`; also in `claim` of PM, dual-deploy, competing-team-lead at blocker | field scope + persona lock |
| 02 | devils-advocate `"contradict"` | in `ask` only | field scope |
| 02 | product-manager `"one-off"` (major) | PM said it at **minor**; staff-engineer, sre, dual-deploy said it at major | severity floor + persona lock |
| 03 | security-reviewer `"24"` (**blocker**) | security-reviewer flagged 24h lifetime at **major**; nobody emitted a blocker on this diff | **genuine severity disagreement** |
| 04 | security-reviewer `"rotation"` (major) | security-reviewer at minor; sre at **blocker** and major; devils-advocate at major; staff-engineer at minor | severity floor + persona lock |
| 04 | sre `"rollout"` | sre's `evidence` quotes "phased rollout strategy"; claim says "rollback plan"; devils-advocate has "rollout" at minor | field scope + vocabulary |
| 05 | devils-advocate `"retention"` | compliance, security, air-gap, sre, finops all hit retention/PII; DA did not | persona lock |

The golden-set matcher (`match_finding` in `bin/dc-self-eval.py`) does exact lower-cased substring on `claim` (and optionally `target`) only, with no stemming, no hyphen normalization, no synonym list, and a hard persona lock. Recall as measured is a vocabulary-conformance number, not a detection number.

## Plugin defects found during the run

1. **`agents/test-lead.md` grants only `Read, Grep, Glob`.** No Write tool, so it can never produce `<RUN_DIR>/test-lead-draft.md`; every run that triggers it records `failed_missing_draft`. Confirmed on item 02.
2. **`bin/dc-budget-plan.sh:86` reads `.artifact_type` from the MANIFEST top level; the field is `.detected_type`.** `ARTIFACT_TYPE` is therefore always empty, `always_invoke_on` never matches, and junior-engineer has never spawned on a code-diff. Confirmed on item 03.
3. **`bin/dc-validate-synthesis.sh` banned-token scan is case-insensitive over the whole draft including quoted persona claims.** Failed item 03 on "Approving the fix approves the policy" and item 05 on "the RFC rejected the single option". 2 of 5 syntheses lost to this.
4. **Target-format heterogeneity defeats both the Chair's D-34 candidate set and the synthesis validator.** security-reviewer, compliance-reviewer, finops-auditor, dual-deploy-reviewer emit `INPUT.md:NN` (or `## Section (INPUT.md:NN)`); core personas emit section headings. Same concept, different strings, so "≥2 personas on a target" cannot fire across the boundary, and composite targets trip `top3_off_candidate_set`. Chair flagged this itself on item 04.
5. **`pin_baseline()` copies every directory in `.council/` and ignores `--results-dir`.** A pin taken after a normal working session would carry unrelated runs.
6. **No `/devils-council:self-eval` for Claude Code.** Only `.opencode/commands/self-eval.md` exists; `CHANGELOG.md:54` advertises the slash command.
7. **Structural classifier under-fires on the multi-signal fixture.** Item 04 carries CDK, Helm, air-gap prose, a hot loop, a 14:1 src-vs-test file ratio, and a shared API contract table; only `auth_code_change`, `crypto_import`, `compliance_marker` fired. FinOps, Dual-Deploy, Air-Gap, Performance, Test Lead, Competing Team Lead all stayed silent. `benchmarks/expected/04-multi-signal.yml` says the fixture "triggers multiple bench personas".
8. **Shell-inject classifier does not persist** (known; the command's explicit-fallback block recovered it every time).

## Eval-design findings

1. **Recall measures vocabulary, not detection.** See the miss table.
2. **Golden severities are self-referential.** Every `severity:` in `benchmarks/expected/*.yml` has provenance "v1.x benchmark run", i.e. what the council said once. Item 03's `blocker` on DC-03-01 is the council's own past output, not an independent standard; today's council said major.
3. **The 4-persona pin is not comparable to a 9-persona run.** v1.5.2 produced 45 findings; v1.9.0 produced 187 from the same five artifacts. Any count-based metric (findings, majors, blockers) moved by roster growth, not behaviour change.
4. **Severity inflation on the clean artifact is real and roster-driven.** Item 05: 2 blockers (compliance GDPR 5(1)(e); dual-deploy no bundled Redis) and 26 majors on a 19-line RFC whose golden caps are 0 / 1. The v1.5.2 core-four run produced 5 minors. Core personas alone this run produced 0 blockers / 14 majors / 5 minors, so the core four inflated too, but bench personas contributed both blockers and 12 of the 26 majors.
5. **`not_expected` works and is the right false-positive tool.** It fired correctly twice on item 05 and zero times elsewhere. It is unused on the two fixtures the self-eval-precision patch proposed for fabrication detection.
6. **Precision as "unmatched = FP" would score this run at ~5%** (9 matched of 187). Every one of the 178 "false positives" I spot-checked is a grounded finding with verbatim evidence.

## What this pin is good for

- Re-scoring for free after the matcher is fixed (scorecards are final; nothing here needs re-running).
- A 9-persona reference for finding-count and severity-mix calibration.
- Reproducing the two synthesis validator failures (`SYNTHESIS.md.invalid` preserved in items 03 and 05).

## What it is not

- Not a clean-room run (see deviations).
- Not a cost baseline (cache stats null, token counts approximate).
- Not evidence of a recall regression from v1.5.2. The 40.9% is the matcher.
