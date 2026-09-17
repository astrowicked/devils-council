---
persona: competing-team-lead
run_id: 20260916T175659Z-02-contradiction-seed
artifact_sha256: 304ef5895a8a1f04329f98f9c0627e1764401b7fa9812d77fb7f6a5ce6a3af88
findings:
- id: competing-team-lead-b1a96812
  target: '## Proposal (line 28)'
  claim: Wiring the limiter as the first middleware after auth in `src/api/middleware.ts` puts a new 429 response on every endpoint for every tenant, but the only consumer that signed off is Acme Corp's
    onboarding team -- every other tenant's API client behind that middleware receives a status code it has never seen from us, on by default, with no kill switch, and the plan does not name one of them.
  evidence: Wire it in `src/api/middleware.ts` as the first middleware after auth.
  ask: List the tenants whose clients hit the endpoints behind `src/api/middleware.ts` today and confirm each one handles 429 + `Retry-After`; or scope the limiter to Acme Corp's tenant id for the May 7
    train and widen it in a later release with a per-tenant enable flag.
  severity: blocker
  category: contract-addition
- id: competing-team-lead-d5661a2f
  target: '## Proposal (lines 29-30)'
  claim: Acme Corp's internal CI fleet is the one consumer this ships for, and the plan replaces the 502 it sees today with a 429 without stating that the fleet's HTTP client retries on 429 -- a CI client
    that treats 502 as fatal treats 429 as fatal too, so the demo failure mode changes status code and nothing else.
  evidence: 'Exceeded: return 429 with `Retry-After` header.'
  ask: Get Acme's onboarding team to confirm (with the client library and version) that their CI fleet honors `Retry-After` on 429, and record Acme's measured burst rate from the dry-run next to the 100
    req/sec / 600 req/min defaults so the limiter is shown to admit the demo traffic rather than reject it.
  severity: blocker
  category: consumer-behavior-unverified
- id: competing-team-lead-33f3800e
  target: '## Proposal (line 29)'
  claim: A 100 req/sec burst against a 600 req/min sustained budget means a CI fleet that actually bursts at the ceiling drains the minute in 6 seconds and then receives 429s for the remaining 54 -- for
    Acme's demo that is a 54-second window of rejected calls, which is the exact 'wait for the rate-limit to reset' step the Context section says the script cannot contain.
  evidence: 'Default bucket: 100 req/sec burst, 600 req/min sustained.'
  ask: Derive both numbers from Acme's dry-run traffic profile (peak req/sec and requests per demo minute) and show the arithmetic; if the fleet genuinely bursts near 100/sec, the sustained figure needs
    to cover a full demo minute at that rate or the limiter reproduces the outage it was built to prevent.
  severity: major
  category: contract-arithmetic
- id: competing-team-lead-03ed0d37
  target: '## Proposal (line 27)'
  claim: An in-memory bucket keyed by tenant id is a per-replica limit, so the 600 req/min Acme's onboarding team signed off on is really 600 × (API replica count) and drifts on every scale event -- the
    plan never states the replica count, so the contract the customer approved is not the contract that ships.
  evidence: Add `src/quota/limiter.ts` with an in-memory token bucket keyed by tenant id.
  ask: State the API replica count in the May 7 train and either document the effective per-tenant limit as N × bucket to Acme, or back the bucket with the shared store the API already uses so the number
    Acme was told is the number enforced.
  severity: major
  category: contract-drift
- id: competing-team-lead-0ed78704
  target: '## Context (lines 13-15)'
  claim: The 502s Acme's CI fleet hits today come from an existing per-tenant soft quota that this plan never names, never gives numbers for, and never positions relative to the new limiter -- if that soft
    quota trips below 600 req/min, Acme's fleet passes the new 429 gate and still receives the 502s the demo is trying to eliminate.
  evidence: their internal CI fleet can exceed our per-tenant soft quota and produce
  ask: Name the component that enforces the soft quota and its threshold for Acme's tenant, and state whether the new limiter sits above it with a lower ceiling (so the soft quota is never reached) or whether
    the soft quota is being raised or removed for Acme as part of this train.
  severity: major
  category: contract-overlap
dropped_findings: []
---

## Summary

This plan names exactly one consumer -- Acme Corp's internal CI fleet -- and then ships a change whose contract surface is every endpoint behind `src/api/middleware.ts` for every tenant, on by default, with no flag and no kill switch. The tenants who did not sign off are the unnamed victims: they inherit a 429 they have never received from us on the May 7 train, and the artifact gives no way to find out who they are or whether their clients retry. Scoping the limiter to Acme's tenant id for this release closes that hole without touching the demo timeline.

Even for the one named consumer the contract is unverified. The plan swaps 502 for 429 without establishing that Acme's CI client honors `Retry-After`, sets a 100/sec burst over a 600/min budget that a fleet bursting at the ceiling exhausts in six seconds, enforces that budget per replica rather than per tenant, and leaves the existing soft quota that produces today's 502s completely unnamed. Each of those is a question Acme's onboarding team can answer in a day; none of them is answered here.
