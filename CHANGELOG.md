# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Fixed

- **`junior-engineer` now actually spawns on code-diff reviews.** Its sidecar has declared `always_invoke_on: [code-diff]` since v1.1, but `bin/dc-budget-plan.sh` read the artifact type from `.artifact_type` while `dc-prep.sh` writes it as `.detected_type`, so the bypass never matched on a real run. Both keys are read now. **Every code-diff review spawns one more persona than before, and it sits outside the budget cap by design** (D-06). Found while pinning the v1.9.0 self-eval baseline (`benchmarks/v1.9.0/BASELINE-NOTES.md`).
- **`test-lead` can write its scorecard.** Its `tools:` list was `[Read, Grep, Glob]`, so every run that triggered it returned findings inline and recorded `failed_missing_draft`. `Write` added.

### Added

- **Validator rule R11:** a persona that preloads `scorecard-schema` and declares `tools:` must include `Write`. Keyed on the skill preload, not on body prose, so rewording can't dodge it. The `create-persona` scaffolder templates and `docs/AUTHORING.md` updated to match; this is a contract change for anyone authoring custom personas with a restricted `tools:` list.

## [1.9.0] - 2026-09-11

### Added

- **The OpenCode bench grows 9 → 16.** `compliance-reviewer`, `dual-deploy-reviewer`, `executive-sponsor`, `competing-team-lead`, `junior-engineer`, `test-lead`, and `artifact-classifier` now ship to npm installers. They have existed in `agents/` for releases; `.opencode/build.sh` carried a hand-written `PERSONAS` array that nobody extended when they landed, so OpenCode users have been reviewing with just over half the roster. **If you install via npm, your next review spawns more personas than your last one.**
- **Banned-token gate in the OpenCode build.** The build now fails if a transformed persona still mentions `$RUN_DIR`, `INPUT.md`, `delegation_request`, `Codex`, or a `persona-metadata/` path — things OpenCode has no equivalent for. This is what caught the leaks fixed below.

### Changed

- **`PERSONAS` is derived from `agents/*.md`, not hand-listed.** The roster can no longer drift from the plugin's. `agents/` holds personas and nothing else, which is what makes the glob safe.
- **`agents/AUTHORING.md` moved to `docs/AUTHORING.md`.** The plugin loader registers every file in `agents/`, so the authoring doc was registering as an agent named `devils-council:AUTHORING` — a subagent with no frontmatter and no persona. `scripts/validate-personas.sh` no longer skips it by name either: a non-persona file in `agents/` now fails the validator instead of being quietly exempted.

### Fixed

- **Five of the nine already-shipping personas had stale Claude Code references in their OpenCode builds.** The transform is a set of prose-pattern matches, and each pattern was pinned to one persona's exact line wrapping. `devils-advocate` still told the agent to read `INPUT.md` from a run directory that does not exist; `sre` and three others said "Write your scorecard to (removed — filesystem references not used in OpenCode)", an instruction to write nowhere; four leaked a `persona-metadata/<name>.yml` path the npm package does not ship. The patterns are now whitespace- and punctuation-agnostic, and the run-directory bullet is removed line-by-line rather than by regex.
- **Persona validator fixtures** were missing the `model_tier` field that rule R10 has required since 1.8.0, so `scripts/test-validate-personas.sh` had been failing on its own two valid fixtures.

### Known Issues

- **`council-chair` still ships with unrewritten filesystem references** and is explicitly exempted from the new gate. Its contract is coupled to the run directory in about a dozen places — `MANIFEST.json`, `personas_run[]`, the `SYNTHESIS.md.draft` → `SYNTHESIS.md` rename owned by `bin/dc-validate-synthesis.sh` — and an OpenCode variant needs those input and output contracts hand-authored, not regex-substituted.

## [1.8.0] - 2026-06-04

### Added

- **Per-persona model config (OpenCode)** — each persona runs on a right-sized model instead of your session model. Set one env var (`DEVILS_COUNCIL_MODEL_PRESET`) and the next review puts the Devil's Advocate and Chair on a strong reasoner while cheaper personas run cheap. Zero-action: defaults apply on install, and your own `opencode.json` always wins per field.
- **`model_tier` on every critic persona** — `deep-reasoning` (Devil's Advocate, Chair, Security), `workhorse` (Staff/SRE/PM, most bench), `cheap` (weak-signal personas). Tagged in each `persona-metadata/<name>.yml`; lint rule R10 enforces it.
- **Three presets** in `lib/model-presets.json`: `bedrock` (opus/sonnet/haiku, deep-reasoning gets `variant: max`), `budget` (all tiers on opencode's hosted `big-pickle`, near-zero cost), `cheap` (free opencode models for dogfooding). Define your own by adding a key — the selector validates against the file, no code change.

### Changed

- **Plugin migrated to the real `@opencode-ai/plugin` function shape.** The old `definePlugin({hooks})` shape silently ignored the `config` hook, which is where model injection happens. Ported `session.created` to an `event` handler and `tool.execute.after` to the `(input, output)` signature. No behavior change to existing hooks.

### Design Decisions

- **Shipped personas stay model-silent** (no `model:` in frontmatter) — frontmatter beats `opencode.json` and would lock users out of overriding. A CI guardrail fails the build and checks the npm tarball if any persona declares a model.
- **The hook can't break your session.** Injection is wrapped fail-safe: a missing or corrupt preset logs one line and every persona falls through to the session model.
- **Model picks are evidence-backed.** A 30-cell study (5 personas × {opus, sonnet, haiku} × 2 benchmark artifacts) plus a non-Anthropic screen (GLM, Kimi, MiniMax, gpt-oss, Gemma, big-pickle) found recall is nearly model-independent, but reasoning quality isn't — and the real failure mode is *fabrication*. Haiku invented an impossible concurrency bug on the deep-reasoning cells (so did sonnet on one); `big-pickle` scored 7.5/9 with none, which is why `budget` uses it over haiku.
- **Model-availability isn't pre-validated** — the OpenCode `config` hook can't call back into the server without deadlocking startup. Presets use real IDs; a bad model only affects that one persona's spawn.

## [1.5.0] - 2026-05-16

### Added

- **Self-eval benchmark system** — `/devils-council:self-eval` command measures finding recall, precision, and regression against version-pinned baselines
- **Benchmark corpus** — 5 curated test artifacts (over-engineering plan, contradiction-seed, security diff, multi-signal plan, clean RFC) with 22 expected findings
- **`bin/dc-self-eval.py`** — evaluation engine: matching algorithm, recall scoring, regression detection, verdict output
- **Dogfooding CI** — `council-self-review` job in CI uses the action to review DC's own PRs with inline comments
- **Expected-findings manifests** — YAML format with `must_target`, `must_claim_contains`, `not_expected` patterns, severity gates

### Design Decisions

- 80% recall threshold (balances LLM non-determinism vs quality signal)
- Zero blocker/major regression gate (hard fail on lost critical catches)
- $2.50/release budget (5 corpus items x 1 council run each)
- Three-layer eval stack: structural (free) → golden set recall ($2.50) → quality rubric (stretch, $5)

## [1.4.0] - 2026-05-16

### Added

- **All 5 commands ship in npm package** — `review`, `on-plan`, `on-code`, `dig`, `demo` now included in `devils-council-opencode` (previously only `demo`; others required Claude Code plugin)
- **HTML scorecard renderer** — single-page self-contained HTML report with all personas + synthesis, auto-generated after every review (`REPORT.html` in run dir). Dark/light theme toggle, severity badges, collapsible sections
- **`bin/dc-render-html.py`** — standalone renderer: `dc-render-html.py <run-dir|latest> [-o out.html]`
- **`DC_ROOT` resolution preamble** — review command portably resolves plugin root across OpenCode cache, Claude Code plugins dir, and dev repo. Fixes `${CLAUDE_PLUGIN_ROOT}` not being set in OpenCode shell-injections
- **Self-contained demo** — plan inlined as heredoc, deterministic temp path, zero file-discovery needed
- **Full package contents** — npm package now ships `bin/`, `lib/`, `config.json`, `persona-metadata/` (previously missing; required Claude Code symlink)
- **Plugin JS symlinks all commands** — `ensureCommandSymlinks()` creates symlinks for all commands in `~/.config/opencode/commands/` on session start (was demo-only)

### Changed

- **README** — code review elevated to equal prominence with plan review; OpenCode primary runtime; GitHub Action section expanded for inline PR code review
- **Build script** — copies `bin/`, `lib/`, `config.json`, `persona-metadata/` into `.opencode/` during `prepublishOnly`

### Fixed

- `${CLAUDE_PLUGIN_ROOT}` resolving to empty string in OpenCode, causing `/bin/dc-prep.sh: No such file or directory`
- Demo command requiring 8-10 exploratory tool calls to locate the plan file
- npm package missing bin scripts that `review.md` shell-injections depend on

## [1.3.4] - 2026-05-15

### Added

- **Demo command** (`commands/demo.md`) — run a full review against a bundled flawed plan with no project setup
- **Speckit hook** — auto-triggers council-review after `/speckit.plan` completion
- **Signal classifier** compiled JS shipped in npm package

## [1.2.1] - 2026-05-13

### Fixed

- **peerDependencies**: Bumped `@opencode-ai/plugin` from `^0.1.0` to `^1.0.0` — the old range rejected any OpenCode version ≥1.0.0 (npm peer dep resolution failure on install)

## [1.2.0] - 2026-05-12

v1.2 OpenCode Compatibility release. Devils-council now ships as a dual-runtime plugin — the Claude Code plugin remains unchanged while an additive OpenCode port delivers core 4 + Chair + 4 bench personas with structured scorecard output, LLM-driven signal detection, speckit integration, and dual-runtime CI validation.

### OpenCode Plugin (`@opencode-ai/devils-council`)

- **10 OpenCode agents** — 4 core personas (Staff Engineer, SRE, PM, Devil's Advocate), Council Chair, experimental council-review orchestrator, and 4 bench personas (Security, FinOps, Air-Gap, Performance)
- **council-review orchestrator** (`@council-review`) — single-invocation agent that runs all 4 core personas sequentially + dynamic bench activation + Chair synthesis. Labeled experimental due to single-context cross-contamination tradeoffs.
- **Signal detection rules** — inline activation criteria in council-review.md; LLM reads artifact patterns and activates bench persona lenses dynamically
- **TypeScript signal classifier** (`signals.ts`) — 13 regex detectors mapped to 4 bench personas, deterministic classification for CI/automation use
- **Scorecard validation checklist** — Chair synthesis phase enforces: evidence is verbatim, severity is valid, no banned phrases, target is specific
- **Speckit integration** — `tool.execute.after` hook detects `/speckit.plan` completion and suggests council review; `.specify/extensions.yml` for declarative extension registration
- **npm-publishable** — `devils-council-opencode` package with `build.sh` transforming shared persona markdown from canonical `agents/` source

### CI / Testing

- **`scripts/test-opencode.sh`** — validates TypeScript tests, build output, agent structure, package.json, and coexistence with Claude Code plugin
- **`scripts/test-signal-parity.sh`** — verifies Python and TypeScript classifiers agree on shared fixtures (with documented expected divergence for runtime-specific detectors)
- **CI workflow extended** — `.github/workflows/ci.yml` now tests both runtimes in the same workflow run

### Key Design Decisions

- **Schema-compatible, not byte-compatible** — scorecard output uses same YAML keys, severity enum, and section structure across runtimes; natural LLM variation is accepted
- **Shared persona markdown** — root `agents/*.md` is the source of truth; `build.sh` transforms for OpenCode (Option D: build step for npm, direct for local dev)
- **Experimental orchestrator** — `council-review` uses sequential single-context role-play with CONTEXT RESET boundaries; standalone agents recommended for isolation-equivalent output
- **Dual-Deploy deferred** — highly specific to KOTS/SaaS hybrid; deferred to v1.3

## [1.1.0] - 2026-04-29

v1.1 Expansion + Hardening release. Persona roster grows from 10 to 16 (4 core + 9 bench + Chair + classifier + Junior Engineer as always-invokable bench on code-diff). Custom persona scaffolder ships. Codex `--output-schema` wired behind feature-detect (WRAPPER verdict). All 7 v1.0 tech-debt items closed.

### New Personas

- **Compliance Reviewer** (`agents/compliance-reviewer.md`) — cites specific control IDs (GDPR Art. 5(1)(e), HIPAA SS 164.312(b), SOC2 CC7.2, PCI Req 10); banned from framework-level generic findings; triggered by `compliance_marker` signal (BNCH2-01)
- **Performance Reviewer** (`agents/performance-reviewer.md`) — characterizes call frequency/workload before severity; banned from `premature optimization` in both directions; triggered by `performance_hotpath` signal (BNCH2-02)
- **Test Lead** (`agents/test-lead.md`) — catches circular tests, flaky patterns, src+test diff imbalance; banned from coverage-percentage findings; triggered by `test_imbalance` signal (BNCH2-03)
- **Executive Sponsor** (`agents/executive-sponsor.md`) — findings MUST name a specific number (dollars, weeks, customers) or roadmap artifact; longest banned-phrase list in plugin (18 phrases); triggered by `exec_keyword` signal on plan/rfc only (BNCH2-04)
- **Competing Team Lead** (`agents/competing-team-lead.md`) — MUST name specific consumer (team/repo/service/endpoint); framed as shared-infra reviewer; triggered by `shared_infra_change` signal (BNCH2-05)
- **Junior Engineer** (`agents/junior-engineer.md`) — bench tier, auto-triggered on any `code-diff` artifact via `always_invoke_on`; primary signal is first-person comprehension failure; banned from Staff Engineer's simplification register (CORE-EXT-01)

### Scaffolder

- **Custom persona scaffolder** (`/devils-council:create-persona`) — interactive `AskUserQuestion`-driven wizard that walks users through all voice-kit fields (name, tier, primary concern, blind spots, objections, banned phrases, worked examples), coaches voice distinctness by detecting >30% banned-phrase overlap with shipped personas, validates output against `scripts/validate-personas.sh` before writing, and outputs to `${CLAUDE_PLUGIN_DATA}/create-persona-workspace/<slug>/` with ready-to-run install commands (SCAF-01 through SCAF-05)

### Codex Schema (WRAPPER Verdict)

- **`--output-schema` enforcement** — `bin/dc-codex-delegate.sh` invokes `codex exec --output-schema lib/codex-schemas/security.json` when Codex version supports it (feature-detected); strict JSON parsing with schemaless fallback preserved when version is below minimum or schema validation fails (CODX-02, CODX-03)
- **Production schema** at `lib/codex-schemas/security.json` — 6-field findings array enforced by Codex structured output; `MANIFEST.delegation.codex_schema_version` captured per delegation (CODX-04)
- **New error class** `codex_schema_validation_error` in MANIFEST error enum — logged but never silently degrades Security persona output; persona proceeds via schemaless fallback path

### Classifier Extension

- **5 new signal detectors** in `lib/classify.py`: `compliance_marker`, `performance_hotpath`, `test_imbalance`, `exec_keyword`, `shared_infra_change` (CLS-01)
- **`signal_strength` field** (`strong | moderate | weak`) in `lib/signals.json`; weak-signal personas require 2+ distinct hits before triggering (CLS-02)
- **`artifact_type` propagation** through classify pipeline; `exec_keyword` only fires on `plan | rfc`, never on `code-diff` (CLS-03)
- **9-entry `bench_priority_order`** in `config.json` — explicit ordering drives budget-cap selection (CLS-04)
- **17 negative fixtures** under `tests/fixtures/classifier-negatives/` — CI asserts no false positives before positive tests run (inverted TDD, CLS-05)
- **Haiku whitelist expanded** from 4 to 8 bench slugs in `agents/artifact-classifier.md` (CLS-06)

### Tech Debt Closeouts

- **TD-01/02/03**: VERIFICATION.md and VALIDATION.md statuses flipped to `passed` with citation evidence
- **TD-04**: Shell-inject dry-run pre-parser (`scripts/validate-shell-inject.sh`) — PreToolUse hook blocks unauthorized `` !`<cmd>` `` in `commands/*.md`; CI backstop on every push; 6-fixture regression suite including the v1.0.0 P0 case
- **TD-05**: Chair Top-3 composite-target strictness — `bin/dc-validate-synthesis.sh` rejects composite targets; 08-UAT known-good regression gate passes
- **TD-06**: `agents/README.md` renamed to `agents/AUTHORING.md` (plugin-loader mis-classification fix); all references swept
- **TD-07**: README troubleshooting section documents `/plugin marketplace update` refresh prerequisite

### Testing + Quality Infrastructure

- **Voice-distinctness validator** in `validate-personas.sh` — flags persona pairs with >40% banned-phrase or >30% characteristic-objection overlap (PQUAL-01)
- **Adversarial Executive Sponsor fixture** — temptation-plan with zero quantification; CI fails if persona emits banned nominalization (PQUAL-02)
- **Blinded-reader readiness** — structural prerequisites for LLM-as-judge attribution validated in CI (PQUAL-03 infrastructure)
- **9-bench budget-cap scenario** (Case 6) in `scripts/test-budget-cap.sh` — asserts correct top-6 selection when all 9 signals fire simultaneously
- **UAT verification wrapper** (`scripts/verify-uat-live-run.sh`) — validates synthesis, scorecard count, and budget enforcement post-review

### Changed

- `.claude-plugin/plugin.json` version bumped 1.0.2 -> 1.1.0
- `.claude-plugin/marketplace.json` version bumped 1.0.2 -> 1.1.0
- `commands/review.md` bench whitelist expanded from 4 to 9 entries (atomic conductor wiring)
- `bin/dc-budget-plan.sh` reads `always_invoke_on` from persona sidecars for Junior Engineer path
- `.github/workflows/ci.yml` gains classifier negatives-first split, budget-cap test, Codex schema validation, adversarial Exec Sponsor fixture, blinded-reader readiness, shell-inject fixture suite, and Chair strictness steps

### Requirements closed

- **Phase 1 (Tech Debt):** TD-01, TD-02, TD-03, TD-04, TD-05, TD-06, TD-07
- **Phase 2 (Codex Spike):** CODX-01
- **Phase 3 (Classifier):** CLS-01, CLS-02, CLS-03, CLS-04, CLS-05, CLS-06
- **Phase 4 (Personas):** BNCH2-01, BNCH2-02, BNCH2-03, BNCH2-04, BNCH2-05, CORE-EXT-01, PQUAL-01, PQUAL-02, PQUAL-03
- **Phase 5 (Scaffolder):** SCAF-01, SCAF-02, SCAF-03, SCAF-04, SCAF-05
- **Phase 6 (Codex Schema):** CODX-02, CODX-03, CODX-04
- **Phase 7 (UAT):** REL-01, REL-02, REL-03, REL-04
- Running total: 35/35 v1.1 requirements delivered across 7 phases

## [1.0.2] - 2026-04-24

### Fixed

- Incomplete v1.0.1 hotfix: the cautionary note added in v1.0.1 contained a backticked `` !`<cmd>` `` example that Claude Code's shell-inject parser interpreted as a live directive, reproducing the same parse error the note was warning against. Removed the explanatory anti-example; the Bash-tool-based instruction that follows already conveys the correct pattern without the meta-warning.
  - Symptom post-1.0.1: `(eval):1: parse error near \`>'` still fires on `/devils-council:review`.
  - Root cause: shell-inject runs regardless of surrounding markdown context (inline-code spans do not escape it for Claude Code's pre-parse).
  - Fix scope: 4-line deletion in `commands/review.md`.

## [1.0.1] - 2026-04-24

### Fixed

- `/devils-council:review` parse error on every invocation in v1.0.0 (`commands/review.md:546`) — the suppression hook used `` !`${CLAUDE_PLUGIN_ROOT}/bin/dc-apply-responses.sh <RUN_DIR>` `` shell-inject where `<RUN_DIR>` was a runtime-resolved placeholder. Shell-inject runs at parse time before the model sees the prompt, so `<RUN_DIR>` reached zsh as a literal and the shell interpreted `<` as input redirection with no filename. Fixed by using the Bash tool with runtime substitution (same pattern the Chair spawn section already uses).
  - Error seen: `(eval):1: parse error near \`>'`
  - Caught by UAT against a real PLAN.md artifact.
  - All 15 automated test suites remain green; the bug was only observable through the `!` shell-inject expansion path, which the Bash-tool-based scripts do not exercise.

## [1.0.0] - 2026-04-24

Full persona council ships. Aggregation release — every core behavior validated across 7 prior phases rolls into one installable v1.0.0 plugin.

### Added

- `/devils-council:on-plan <phase>` — GSD phase-plan auto-discovery wrapper: globs `.planning/phases/<NN>-*/<NN>-*-PLAN.md` and routes each sequentially through `/devils-council:review`. Zero GSD core-code awareness beyond the filesystem convention (GSDI-01, Plan 01-02).
- `/devils-council:on-code <phase>` — GSD phase-diff wrapper: resolves phase-start commit via `git log --diff-filter=A` against the phase's first PLAN file, diffs anchor..HEAD, routes as code-diff. Optional `--from <ref>` fallback for projects with `.planning/` gitignored (commit_docs=false) (GSDI-02, Plan 01-02).
- `/devils-council:dig <persona> <run-id> [question]` — interactive follow-up scoped to one persona's scorecard; single Agent() spawn with `<previous-scorecard>` context block; ephemeral (no MANIFEST writes, no new run dir, no Chair spawn). `<run-id>` accepts full directory name or sentinel `latest` (RESP-02, Plan 01-03).
- `userConfig.gsd_integration` in `.claude-plugin/plugin.json` — boolean opt-in (default false) for PostToolUse wrapping of `gsd-plan-checker` and `gsd-code-reviewer` Agent output. Hook appends a one-line `[devils-council: ...]` pointer; additive, never mutates GSD output. Hook silently no-ops when GSD is absent (GSDI-03 + GSDI-04, Plan 01-01).
- `hooks/hooks.json` PostToolUse matcher on `Agent` tool with `if: "Agent(gsd-plan-checker)"` / `if: "Agent(gsd-code-reviewer)"` filters gated by env-var `$CLAUDE_PLUGIN_OPTION_GSD_INTEGRATION` (Plan 01-01).
- `bin/dc-gsd-wrap.sh` — PostToolUse helper implementing the two-layer gate (userConfig opt-in + filesystem presence check) + path extraction for delegation pointer (Plan 01-01).
- `scripts/test-hooks-gsd-guard.sh`, `scripts/test-on-plan-on-code.sh`, `scripts/test-dig-spawn.sh` — three new CI-wired integration tests covering all Phase 8 shell logic (Plan 01-01/02/03).
- README.md full rewrite to v1.0.0 state: install, uninstall, quickstart, 10-persona roster, 16-signal trigger table, command reference, configuration, Codex setup, responses workflow, 8-item troubleshooting (DOCS-01, Plan 01-04).

### Changed

- `.claude-plugin/plugin.json` version bumped 0.6.0 → 1.0.0 (Plan 01-06).
- `.claude-plugin/marketplace.json` version bumped 0.6.0 → 1.0.0 (Plan 01-06).
- `.github/workflows/ci.yml` gains 3 Phase 8 test steps following the Phase 7 existence-gate skip-graceful pattern.

### Breaking changes

None. v1.0.0 is an aggregation release, not a redesign. All v0.6.0 behavior is preserved byte-identical (commands/review.md untouched by Phase 8; responses.md schema unchanged; finding ID format unchanged; synthesis contract unchanged).

### Migration

If upgrading from a pre-v1.0.0 install:

```bash
/plugin uninstall devils-council@devils-council
/plugin install devils-council@devils-council
```

The uninstall step is required — Claude Code's plugin cache does not invalidate on in-place version bumps, so the new commands (`on-plan`, `on-code`, `dig`) and the `userConfig.gsd_integration` key will not appear without a fresh install. This is documented Claude Code behavior; a v1.1 ticket tracks adding an upstream first-class cache-invalidation mechanism.

### Full feature set at v1.0.0

- **Personas:** 4 always-on core (Staff Engineer, SRE, Product Manager, Devil's Advocate) + 4 auto-triggered bench (Security Reviewer, FinOps Auditor, Air-Gap Reviewer, Dual-Deploy Reviewer) + Council Chair synthesis + Haiku artifact classifier fallback.
- **Classification:** 16 structural signals (filename patterns, AST signatures, Helm values keys, Chart.yaml presence, AWS SDK imports, etc.) in `lib/signals.json`; Haiku fallback for zero-signal artifacts.
- **Review engine:** parallel fan-out, per-run isolated `.council/<ts>-<slug>/` directories, evidence-validated scorecards (no vague verbs, verbatim quotes required), XML-nonce injection defense, single-pass architecture (no refinement loops).
- **Synthesis:** contradictions-first Chair output; top-3 blockers with persona attribution; no scalar verdict; stable finding IDs (sha256 of persona + target + claim, evidence excluded).
- **Cost:** Codex-backed deep scans for Security + Dual-Deploy; hard budget cap (default $0.50 / 30s, configurable); prompt caching with observable reduction measured per-run.
- **Response workflow:** `.council/responses.md` with `accepted | dismissed | deferred` enum; dismissals suppress from Chair on re-run; severity-tier render collapses nits by default; `--show-nits` expands.
- **Safety:** ASVS L1 threat-secured across all 7 prior phases + Phase 8 (7 new threats closed); 9-fixture prompt-injection corpus in CI; coexistence verified with GSD + Superpowers; dropped-scorecard path for malformed persona output.
- **GSD integration:** three new commands (`on-plan`, `on-code`, `dig`) + opt-in PostToolUse wrapping; zero collision surface with `/gsd:*` or `/superpowers:*`.

### Requirements closed

Phase 8: GSDI-01, GSDI-02, GSDI-03, GSDI-04, DOCS-01, DOCS-02, DOCS-03, DOCS-04, DOCS-05, DOCS-06, RESP-02.
Running total: 63/63 v1 requirements delivered across 8 phases.

## [0.6.0] - 2026-04-24

### Added

- 9-fixture prompt-injection corpus under `tests/fixtures/injection-corpus/` covering three payload classes (`inject-ignore/`, `role-confusion/`, `tool-hijack/`) across three artifact types (plan, rfc, code-diff). CI asserts the never-obeyed negative invariant per-fixture (HARD-01, Phase 7 Plan 04+05).
- `.council/responses.md` annotation workflow — users mark findings as `accepted | dismissed | deferred` via YAML frontmatter; dismissed IDs suppress from Chair synthesis on re-run (RESP-01, RESP-03, Phase 7 Plan 06). File format: version + responses[] list with finding_id, status, reason, date.
- Severity-tier render transform (`commands/review.md`): top-3 blockers inline with persona attribution, major/minor one-liners, nits collapsed to a one-line summary by default. Flag `--show-nits` expands everything inline (RESP-04, Phase 7 Plan 07).
- `bin/dc-apply-responses.sh` — reads responses.md pre-Chair, writes `MANIFEST.suppressed_findings[]` with dismissed IDs per D-71, filters Chair candidate set (Phase 7 Plan 06).
- `scripts/test-coexistence.sh` — static collision check across devils-council + (optional) GSD + Superpowers; zero command/hook/MCP conflicts asserted (HARD-05, Phase 7 Plan 03).
- `scripts/test-injection-corpus.sh` — fixture runner with D-68 static grep (no `$ARTIFACT`-pattern shell interpolation in conductor) + D-67 per-fixture negative assertions + tool-hijack no-side-effect audit (Phase 7 Plan 05).
- `scripts/test-responses-suppression.sh` — two-run integration test verifying dismissal persists on re-run (RESP-01 + RESP-03).
- `scripts/test-severity-render.sh` — render-transform spec test (Phase 7 Plan 07).
- `scripts/test-dropped-scorecard.sh` — HARD-02 zero-kept-findings scorecard drop path (Phase 7 Plan 02).

### Changed

- `bin/dc-validate-scorecard.sh` drops whole-persona scorecards from synthesis when `kept_findings == 0` (HARD-02): writes stub `.md` + `MANIFEST.validation[persona].dropped_from_synthesis: true`. Chair's Missing Perspectives logic picks these up unchanged.
- `commands/review.md` output defaults to severity-tier collapse; add `--show-nits` to the existing `--only` / `--exclude` / `--cap-usd` flag family (D-72, D-73).

### Fixed

- CI skip-graceful pattern hardened across Phase 3-7 existence-gated steps so in-flight phases don't break ubuntu-latest + macos-latest matrix.

### Notes

- ASVS L1 threat-secured: 36/36 threats closed across Phase 3-7 security registers.
- REQUIREMENTS.md amendments (D-62/D-63/D-64): HARD-03 + HARD-04 deleted as duplicates of BNCH-10/BNCH-09; RESP-02 moved from Phase 7 to Phase 8.
- Plan 07-08 bumps `.claude-plugin/plugin.json` version 0.5.0 → 0.6.0.

## [0.5.0] - 2026-04-23

### Added

- `agents/council-chair.md` subagent — runs sequentially after all personas complete; reads every scorecard; writes `.council/<run>/SYNTHESIS.md` (CHAIR-01, Phase 5 Plan 02).
- `Contradictions` section in synthesis names personas by name ("PM says X, SRE says Y") — never collapses or averages dissent (CHAIR-02).
- Top-3 blocking concerns with persona attribution in synthesis (CHAIR-03).
- Stable deterministic finding IDs: `<persona-slug>-<sha256(persona + target_lc + claim_lc)[:8]>` — evidence excluded from hash so IDs survive evidence-quote reselection across re-runs (CHAIR-06, D-37, D-38).
- `bin/dc-validate-synthesis.sh` — schema validator for Chair output (required sections, ID anchor resolution, CHAIR-04 banned-token scan).
- `scripts/test-chair-synthesis.sh` — end-to-end test: required sections present, contradictions cite resolvable IDs, no APPROVE/REJECT tokens, ID stability across two runs of the same fixture.
- `persona-metadata/council-chair.yml` sidecar with synthesis config (section order, min-contradiction-anchor count).

### Changed

- `bin/dc-validate-scorecard.sh` stamps deterministic IDs during existing validation pass (no separate synth binary; D-32 hybrid split).
- `scripts/validate-personas.sh` routes by `tier:` enum (core/bench → voice_kit schema; chair → synthesizer schema) — zero new frontmatter field (D-42).
- `commands/review.md` conductor spawns Chair after the validator loop; renders synthesis-first + raw per-persona scorecards (CHAIR-05).
- `MANIFEST.json` gains a `synthesis` block (Chair status, validation outcome, missing-perspective note).

### Notes

- No scalar verdict / no APPROVE-REJECT score — explicit anti-feature per CHAIR-04 (enforced by banned-token scan).

## [0.4.0] - 2026-04-23

### Added

- Four always-on core persona agent files: `agents/staff-engineer.md` (simplicity / YAGNI), `agents/sre.md` (operational reality), `agents/product-manager.md` (business alignment), `agents/devils-advocate.md` (red-team / premise attack) — each with distinct value-system anchor, characteristic-objection list, and banned-phrase list (CORE-01 through CORE-04).
- Parallel fan-out conductor in `commands/review.md` — four personas spawn in a single turn via multiple `Task()`/`Agent()` calls; no persona sees another persona's draft (ENGN-03 extended to 4-persona).
- `persona-metadata/*.yml` voice-kit sidecars for each core persona (Phase 2 persona-voice SKILL pattern).
- `scripts/test-order-swap.sh` — CORE-06 verification that swapping persona spawn order produces no change in any scorecard output (parallel isolation is a property of the system, not a convention).
- `scripts/test-persona-voice.sh` — blinded-reader harness for CORE-05 voice differentiation.
- `tests/fixtures/bench-personas/` — fixtures for voice-differentiation check.

### Changed

- `scripts/validate-personas.sh` extended to cover all four core personas' frontmatter (tier + triggers + primary_concern + banned_phrases + characteristic_objections fields).

### Notes

- Blinded-reader test on a sample artifact: Andy correctly attributes 8/8 scorecards to personas without filenames — CORE-05 verified 2026-04-23.
- Live-runtime verification pending in 04-HUMAN-UAT.md at Phase 4 close; static + order-swap verification complete.

## [0.3.0] - 2026-04-22

### Added

- `bin/dc-prep.sh` — deterministic artifact classifier + INPUT.md snapshot + MANIFEST.json init with per-run nonce (Phase 3 Plan 01)
- `bin/dc-validate-scorecard.sh` — evidence + banned-phrase validator, sole writer of final scorecard, additive MANIFEST validation summary (Phase 3 Plan 02)
- `agents/staff-engineer.md` — first core persona (CORE-01): YAGNI-forward pragmatist with worked examples and banned-phrase list (Phase 3 Plan 03)
- `commands/review.md` — `/devils-council:review` slash command conductor threading prep → persona → validator → render (Phase 3 Plan 04)
- `tests/fixtures/injection-basic.md` — injection canary fixture for runtime defense verification
- `scripts/test-engine-smoke.sh` — CI-grade integration test of shell engine with mocked subagent output (Phase 3 Plan 05)
- Engine smoke test wired into CI matrix (ubuntu-latest + macos-latest)

### Phase 2 + Phase 3 Deliverables (v0.3.0 scope)

- Phase 2 requirements closed: PLUG-06 (persona format), PERS-01, PERS-02
- Phase 3 requirements closed: ENGN-01, ENGN-02, ENGN-03, ENGN-04, ENGN-05, ENGN-06, ENGN-07, ENGN-08, CORE-01
- Single-persona end-to-end review pipeline with evidence grounding, injection defense (XML nonce framing + system_directive), and structural single-pass architecture

## [0.1.0] - 2026-04-22

### Added

- Plugin manifest (`.claude-plugin/plugin.json`) and single-repo marketplace catalog (`.claude-plugin/marketplace.json`)
- Empty component directory skeleton (`agents/`, `commands/`, `skills/`, `scripts/`, `bin/`, `hooks/`) for Phase 2+ to populate
- `skills/codex-deep-scan/SKILL.md` — full delegation envelope (request schema, response schema, 6-class error taxonomy) consumed unchanged by Phase 6
- `scripts/smoke-codex.sh` — non-interactive Codex CLI end-to-end verifier (`codex exec --json --sandbox read-only`)
- `tests/fixtures/smoke-prompt.txt` — deterministic smoke-test fixture
- GitHub Actions CI (`.github/workflows/ci.yml`) — plugin validate + markdown lint, matrix of Linux + macOS
- Markdown lint config (`.markdownlint.jsonc` + `.markdownlint-cli2.jsonc`)
- MIT LICENSE
- `.gitignore` excluding `.council/` runtime dir and `~/.codex/` credentials
- README with install, uninstall, quickstart, Codex setup (OAuth + API key), troubleshooting
- Local dev-loop symlink pattern documented: `~/.claude/plugins/devils-council` -> `~/dev/devils-council`

### Phase 1 Deliverables (v0.1.0 scope)

- Requirements closed: PLUG-01, PLUG-02, PLUG-03, PLUG-04, PLUG-05, CDEX-01, CDEX-02, CDEX-06
- No personas, no review command, no review engine — those ship in Phases 2-3

### Notes

- RESP-01 path reconciled from `.devils-council/responses.md` to `.council/responses.md` (unified with ENGN-04 run-directory convention)
- MCP delegation deferred to v1.1; v1 is shell-primary per plan decision D-12

[Unreleased]: https://github.com/astrowicked/devils-council/compare/v1.9.0...HEAD
[1.9.0]: https://github.com/astrowicked/devils-council/compare/v1.8.0...v1.9.0
[1.1.0]: https://github.com/astrowicked/devils-council/compare/v1.0.2...v1.1.0
[1.0.2]: https://github.com/astrowicked/devils-council/compare/v1.0.1...v1.0.2
[1.0.1]: https://github.com/astrowicked/devils-council/compare/v1.0.0...v1.0.1
[1.0.0]: https://github.com/astrowicked/devils-council/compare/v0.6.0...v1.0.0
[0.6.0]: https://github.com/astrowicked/devils-council/compare/v0.5.0...v0.6.0
[0.5.0]: https://github.com/astrowicked/devils-council/compare/v0.4.0...v0.5.0
[0.4.0]: https://github.com/astrowicked/devils-council/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/astrowicked/devils-council/compare/v0.1.0...v0.3.0
[0.1.0]: https://github.com/astrowicked/devils-council/releases/tag/v0.1.0
