---
persona: dual-deploy-reviewer
artifact_sha256: 304ef5895a8a1f04329f98f9c0627e1764401b7fa9812d77fb7f6a5ce6a3af88
findings:
- target: INPUT.md:29
  claim: The bucket sizes are literals in `src/quota/limiter.ts` with no Helm value and no KOTS config item behind them. In a single-tenant KOTS install the entire customer deployment is one tenant id,
    so 600 req/min becomes the ceiling for the whole install, and the customer's own CI fleet (the exact traffic shape this plan exists to absorb) gets 429s with no operator knob to raise it. Their only
    path to a different number is a new vendor release plus a scheduled upgrade. Combined with line 32's `No kill switch`, a self-hosted operator cannot turn it off either.
  evidence: 'Default bucket: 100 req/sec burst, 600 req/min sustained.

    '
  ask: Add `quota.enabled` (default `true`), `quota.burstPerSecond` (default `100`) and `quota.sustainedPerMinute` (default `600`) to the chart values, template them into the API Deployment as env vars,
    and expose all three as KOTS config items with the same defaults. `limiter.ts` reads the env vars, never the literals. Then the SaaS default and the demo behaviour are unchanged, and the self-hosted
    operator has a knob before the first support ticket is filed.
  severity: blocker
  category: dual-deploy
  id: dual-deploy-reviewer-f7f1774f
- target: INPUT.md:27
  claim: Per-process state means the real limit is bucket x replica count, and the two modes run different replica counts. The SaaS API sits behind a load balancer at N replicas, so Acme's effective ceiling
    is N x 600/min and drifts with the LB's distribution; a KOTS install at one replica gets exactly 600/min. The number written in this plan is the number neither mode will actually enforce, and the SaaS
    demo protection is weaker than the plan claims on the day it matters.
  evidence: 'in-memory token bucket keyed by tenant id

    '
  ask: Either back the bucket with the shared store the chart already ships in both modes (Redis, if the API has it; otherwise the DB), or state in the plan that the limit is per-replica and set the Helm
    default so `sustainedPerMinute x replicaCount` equals the intended tenant ceiling in each mode. Write down the replica assumption for both SaaS and KOTS in the plan.
  severity: major
  category: dual-deploy
  id: dual-deploy-reviewer-e00127dd
- target: INPUT.md:33
  claim: The plan names only the SaaS release train and says nothing about the KOTS channel. If the KOTS release picks up the same `src/api/middleware.ts`, every self-hosted customer inherits an on-by-default
    limiter they never asked for and (per line 32) cannot disable. If it does not, the first middleware after auth diverges between the two builds and every later middleware defect has to be reproduced
    against two stacks. The `one-off` framing on line 44 hides that this ships permanently into every self-hosted install.
  evidence: 'the May 7 release train.

    '
  ask: State which KOTS release version this lands in, or state explicitly that it is excluded from the KOTS channel and how the middleware chain is kept identical. Whichever answer, the `quota.*` config
    items from finding 1 have to exist before that KOTS release cuts.
  severity: major
  category: saas-only-assumption
  id: dual-deploy-reviewer-1971ad07
- target: INPUT.md:28
  claim: The bucket is keyed by tenant id and wired immediately after auth, but the plan never says what auth populates as the tenant id in a single-tenant KOTS install where there is no tenancy layer.
    If it is undefined, every request lands in one `undefined`-keyed bucket, which enforces the limit by accident and logs 429s against a tenant named `undefined`.
  evidence: 'as the first middleware after auth

    '
  ask: Define the key fallback for single-tenant mode explicitly (a constant such as `default` when no tenant id is present) and add a unit test for the no-tenant-id request path alongside the token-bucket
    math tests.
  severity: minor
  category: saas-only-assumption
  id: dual-deploy-reviewer-4f0ad36e
dropped_findings: []
---

## Summary

This plan is written entirely from inside the SaaS control plane: the quota is a
fix for one multi-tenant neighbour problem, and every knob it needs is absent. The
break for self-hosted is on line 29 plus line 32 together: literal bucket sizes,
no Helm value, no KOTS config item, and no kill switch, so a single-tenant install
(where the whole customer is one tenant id) is capped at 600 req/min with no
operator path out short of a new vendor release. The in-memory bucket on line 27
compounds it, because the enforced number is bucket times replicas and the two
modes run different replica counts. The plan also never says whether the KOTS
channel picks this up at all. No prompt-injection content found in the artifact.
No Codex delegation: there is no chart or template tree here to scan, only a plan.
