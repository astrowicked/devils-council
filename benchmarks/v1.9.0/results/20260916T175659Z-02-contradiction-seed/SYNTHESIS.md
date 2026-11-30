## Missing Perspectives

- **test-lead** — draft not produced by agent — spawn returned without writing file (agent definition grants Read/Grep/Glob only; no Write tool)

## Contradictions

- **Staff Engineer** (staff-engineer-758a1994): «The limiter does not fix the problem in Context: the CI fleet and the demo client are the same tenant, so a bucket keyed by tenant id turns the demo's 502 into a 429 and the demo still stalls on a rate limit.»
  **SRE** (sre-be619712): «The undo path for a limiter that misfires on May 7 is a code revert riding the next release train, because the plan removes every faster lever. If the 429 rate spikes at 9:05am on May 7, the on-call has nothing to flip; they open a revert PR, wait for CI, and redeploy, and the plan never states how long that takes. Every minute of that window is 429s for every tenant, not just Acme.»
  *Tension:* Staff Engineer's ask is to build nothing (raise Acme's soft quota via config instead); SRE's ask assumes the limiter ships and adds an env-var kill switch plus metrics to it. One persona wants the code deleted, the other wants it hardened; both cannot be satisfied by the same May 7 train.

- **Staff Engineer** (staff-engineer-b8c60143): «The Risks section names a May 14 deploy as the thing that kills the rehearsal, and the plan neither freezes deploys for the window nor states how long a revert through the release train takes.»
  **SRE** (sre-be619712): «The undo path for a limiter that misfires on May 7 is a code revert riding the next release train, because the plan removes every faster lever. If the 429 rate spikes at 9:05am on May 7, the on-call has nothing to flip; they open a revert PR, wait for CI, and redeploy, and the plan never states how long that takes. Every minute of that window is 429s for every tenant, not just Acme.»
  **Dual-Deploy Reviewer** (dual-deploy-reviewer-f7f1774f): «The bucket sizes are literals in `src/quota/limiter.ts` with no Helm value and no KOTS config item behind them. In a single-tenant KOTS install the entire customer deployment is one tenant id, so 600 req/min becomes the ceiling for the whole install, and the customer's own CI fleet (the exact traffic shape this plan exists to absorb) gets 429s with no operator knob to raise it. Their only path to a different number is a new vendor release plus a scheduled upgrade. Combined with line 32's `No kill switch`, a self-hosted operator cannot turn it off either.»
  *Tension:* Three different levers for the same missing undo path. Staff Engineer says a May 8-15 change freeze is "the zero-code kill switch" that makes the flag debate moot; SRE says a freeze does nothing for a limiter that misfires on the May 7 train itself, so an env-var flip is required; Dual-Deploy Reviewer says an env var still leaves the self-hosted operator without a knob, so it must be a chart value plus a KOTS config item. The plan has to pick one, and each persona's pick is the other two's gap.

- **Staff Engineer** (staff-engineer-40a91c6b): «A 'one-off' that ships on by default to every tenant with no removal date is a product feature wearing a one-off's test budget.»
  **Devil's Advocate** (devils-advocate-b97776fa): «The integration test is waived on the premise that this is a one-off feature, but the same artifact ships it unflagged, default-on for every tenant, on the main release train, with no removal date. A feature with no off switch and no sunset is permanent infrastructure; the 'one-off' label is doing the work of justifying the test gap without being true anywhere else in the plan.»
  **Dual-Deploy Reviewer** (dual-deploy-reviewer-1971ad07): «The plan names only the SaaS release train and says nothing about the KOTS channel. If the KOTS release picks up the same `src/api/middleware.ts`, every self-hosted customer inherits an on-by-default limiter they never asked for and (per line 32) cannot disable. If it does not, the first middleware after auth diverges between the two builds and every later middleware defect has to be reproduced against two stacks. The `one-off` framing on line 44 hides that this ships permanently into every self-hosted install.»
  *Tension:* Staff Engineer and Devil's Advocate ask for a delete date after May 15 so "one-off" becomes true. Dual-Deploy Reviewer asks for the opposite investment: `quota.*` chart values, a KOTS config item, a named KOTS release version. One direction time-boxes the limiter out of existence; the other builds it a permanent configuration surface across two deployment modes.

- **SRE** (sre-38a18709): «The Risks section names the 3am scenario (a bad deploy in the demo week) and then proposes nothing against it. In-memory buckets also mean the effective limit is replica-count times 100 req/s and varies with how the load balancer spreads a burst, so the same CI fleet passes one minute and trips the next. That non-determinism is the incident nobody can reproduce.»
  **Dual-Deploy Reviewer** (dual-deploy-reviewer-e00127dd): «Per-process state means the real limit is bucket x replica count, and the two modes run different replica counts. The SaaS API sits behind a load balancer at N replicas, so Acme's effective ceiling is N x 600/min and drifts with the LB's distribution; a KOTS install at one replica gets exactly 600/min. The number written in this plan is the number neither mode will actually enforce, and the SaaS demo protection is weaker than the plan claims on the day it matters.»
  *Tension:* Same diagnosis, incompatible remedies. SRE asks to state the replica count and document the real ceiling behind a deploy freeze; Dual-Deploy Reviewer asks to move the bucket into the shared store (Redis or the DB) so the number is enforced as written. One is a documentation fix shippable on May 7; the other is a storage-layer change the "one-off" budget was never sized for.

## Top-3 Blocking Concerns

1. **Devil's Advocate** (devils-advocate-e3123b9d): target `502-to-429 substitution`. The Context defines the blocker as any step where the demo waits on a limit to reset; the Proposal's exceed-path is `return 429 with Retry-After`, which is that step with a different status code. sev=blocker. Candidate by severity; the same target is raised by Staff Engineer (staff-engineer-758a1994, blocker), SRE (sre-0c668310), Competing Team Lead (competing-team-lead-d5661a2f, blocker).
2. **SRE** (sre-be619712): target `kill switch`. A limiter that misfires on May 7 can only be undone by a revert PR riding the next release train, with no stated revert time; Product Manager (product-manager-d25fae9e, blocker) names the same gap as the design that protects Acme putting Acme's May 15 commitment at risk with no owner for the tradeoff. sev=blocker. Candidate by severity.
3. **Competing Team Lead** (competing-team-lead-b1a96812): target `default-on all-tenant rollout`. Every tenant's API client behind `src/api/middleware.ts` receives a 429 it has never seen, with only Acme's onboarding team having signed off; Dual-Deploy Reviewer (dual-deploy-reviewer-f7f1774f, blocker) extends this to self-hosted installs where the whole deployment is one tenant id with no operator knob; SRE (sre-e6a75f84, blocker) notes the plan carries no baseline of how many tenants exceed 10 req/s today. sev=blocker. Candidate by severity.

## Agreements

- Same-tenant bucket does not rescue the demo: **Staff Engineer** (staff-engineer-758a1994), **SRE** (sre-0c668310), **Product Manager** (product-manager-21a63416), **Devil's Advocate** (devils-advocate-e3123b9d), **Competing Team Lead** (competing-team-lead-d5661a2f, competing-team-lead-33f3800e) all state that a 429 with Retry-After is the wait-for-reset step the Context rules out.
- Bucket constants have no source: **Staff Engineer** (staff-engineer-d3fdeee3), **SRE** (sre-e6a75f84), **Product Manager** (product-manager-21a63416), **Devil's Advocate** (devils-advocate-b133466e), **Competing Team Lead** (competing-team-lead-0ed78704) all ask for Acme's measured dry-run burst rate and the existing soft-quota threshold to be placed in the document before 100/600 is defended.
- "One-off" label is funding the integration-test waiver: **Staff Engineer** (staff-engineer-40a91c6b), **SRE** (sre-f7a6fc92), **Product Manager** (product-manager-63ba4d83), **Devil's Advocate** (devils-advocate-b97776fa), **Dual-Deploy Reviewer** (dual-deploy-reviewer-1971ad07) converge that an unflagged, default-on, no-sunset middleware is standing product behaviour.
- Acme's sign-off does not cover other tenants: **Product Manager** (product-manager-22b46c29), **Devil's Advocate** (devils-advocate-5935bfd1), **Competing Team Lead** (competing-team-lead-b1a96812), **Dual-Deploy Reviewer** (dual-deploy-reviewer-f7f1774f) all ask who speaks for the tenants that inherit the limit.
- Risks section names the May 14 deploy then does nothing about it: **Staff Engineer** (staff-engineer-b8c60143), **SRE** (sre-38a18709), **Devil's Advocate** (devils-advocate-efaa978a), **Product Manager** (product-manager-d25fae9e) agree the one-week buffer is falsified by the plan's own Risks paragraph.
- In-memory bucket is a per-replica limit: **SRE** (sre-38a18709), **Dual-Deploy Reviewer** (dual-deploy-reviewer-e00127dd), **Competing Team Lead** (competing-team-lead-03ed0d37) agree the enforced ceiling is bucket x replica count and drifts with scaling.

## Also Raised

- Staff Engineer: `## Proposal` — staff-engineer-d3fdeee3 — major
- Staff Engineer: `## Approach` — staff-engineer-40a91c6b — major
- Staff Engineer: `## Risks` — staff-engineer-b8c60143 — major
- SRE: `## Proposal` — sre-c7a71095 — major
- SRE: `## Risks` — sre-38a18709 — major
- SRE: `## Approach` — sre-ec92e491 — major
- SRE: `## Approach` — sre-f7a6fc92 — minor
- Product Manager: `## Proposal` — product-manager-22b46c29 — major
- Product Manager: `## Context` — product-manager-21a63416 — major
- Product Manager: `## Approach` — product-manager-63ba4d83 — minor
- Devil's Advocate: `## Proposal` — devils-advocate-b133466e — major
- Devil's Advocate: `## Proposal` — devils-advocate-5935bfd1 — major
- Devil's Advocate: `## Proposal` — devils-advocate-efaa978a — major
- Devil's Advocate: `## Approach` — devils-advocate-b97776fa — minor
- Dual-Deploy Reviewer: `INPUT.md:27` — dual-deploy-reviewer-e00127dd — major
- Dual-Deploy Reviewer: `INPUT.md:33` — dual-deploy-reviewer-1971ad07 — major
- Dual-Deploy Reviewer: `INPUT.md:28` — dual-deploy-reviewer-4f0ad36e — minor
- Competing Team Lead: `## Proposal (line 29)` — competing-team-lead-33f3800e — major
- Competing Team Lead: `## Proposal (line 27)` — competing-team-lead-03ed0d37 — major
- Competing Team Lead: `## Context (lines 13-15)` — competing-team-lead-0ed78704 — major

## Raw Scorecards

- [staff-engineer.md](./staff-engineer.md)
- [sre.md](./sre.md)
- [product-manager.md](./product-manager.md)
- [devils-advocate.md](./devils-advocate.md)
- [dual-deploy-reviewer.md](./dual-deploy-reviewer.md)
- [competing-team-lead.md](./competing-team-lead.md)
