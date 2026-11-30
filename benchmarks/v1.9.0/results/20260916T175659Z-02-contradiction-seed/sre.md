---
persona: sre
artifact_sha256: 304ef5895a8a1f04329f98f9c0627e1764401b7fa9812d77fb7f6a5ce6a3af88
findings:
- target: '## Proposal'
  claim: The undo path for a limiter that misfires on May 7 is a code revert riding the next release train, because the plan removes every faster lever. If the 429 rate spikes at 9:05am on May 7, the on-call
    has nothing to flip; they open a revert PR, wait for CI, and redeploy, and the plan never states how long that takes. Every minute of that window is 429s for every tenant, not just Acme.
  evidence: 'No feature flag. No kill switch. No staged rollout.

    '
  ask: State the revert-to-live time in minutes for the May 7 train, and name who executes it. If it is longer than the demo's tolerance for a 429 burst, add an env-var kill switch (`QUOTA_LIMITER_ENABLED=false`)
    read at request time, not at boot, so disabling it does not itself require a deploy. That is one line of code and it is the entire rollback plan.
  severity: blocker
  category: rollback
  id: sre-be619712
- target: '## Proposal'
  claim: 'The default is unflagged and global, so on May 7 every tenant above 10 req/s sustained (600/60) starts receiving 429s, and the plan carries no baseline of current per-tenant request rates to say
    how many tenants that is. Acme''s own numbers are absent too: the Context says their CI fleet exceeds the soft quota, but never says by how much, so nobody can tell whether 100 req/s burst is above
    or below the burst that produced the 502s. At 100 req/s the bucket is empty after one second and 90 of every 100 subsequent requests are 429s.'
  evidence: 'Default bucket: 100 req/sec burst, 600 req/min sustained.

    '
  ask: Pull the p99 per-tenant req/s and req/min from the last 30 days of access logs before choosing the constants, and list every tenant the 100/600 default would have 429'd. If the answer is anyone other
    than Acme, ship it as a per-tenant override for Acme only with a no-op default for everyone else.
  severity: blocker
  category: blast-radius
  id: sre-e6a75f84
- target: '## Proposal'
  claim: The stated goal is to stop Acme's CI bursts from producing 502s during the demo. A hard per-tenant limiter turns those bursts into 429s on the same tenant id, and the demo presenter shares that
    bucket with the CI fleet. The customer notices the same way they noticed before, just with a different status code, and the demo script still cannot include a wait step. Nothing in the plan separates
    CI-fleet traffic from demo traffic inside the Acme tenant.
  evidence: 'Exceeded: return 429 with `Retry-After` header.

    '
  ask: Say what `Retry-After` value the CI fleet receives and how the demo presenter's requests get through while the fleet is being throttled. If the answer is 'they don't', the limiter does not fix the
    demo; it needs a sub-tenant key (API key or client id) or a bypass for the demo credential.
  severity: major
  category: correctness
  id: sre-0c668310
- target: '## Proposal'
  claim: Placing the limiter first after auth means a thrown exception inside `limiter.ts` (bad tenant id, map growth, a NaN in the refill math) fails every authenticated request for every tenant. The plan
    does not say whether the middleware fails open or closed, and the unit tests cover bucket arithmetic, not the wrapping behaviour.
  evidence: 'Wire it in `src/api/middleware.ts` as the first middleware after auth.

    '
  ask: 'Declare fail-open: wrap the limiter call in try/catch, log and pass through on error, and add a test that a throwing limiter still returns 200. Emit `quota.limiter.error` so the on-call can see
    the limiter is bypassing itself rather than discovering it from a 5xx graph.'
  severity: major
  category: blast-radius
  id: sre-c7a71095
- target: '## Risks'
  claim: The Risks section names the 3am scenario (a bad deploy in the demo week) and then proposes nothing against it. In-memory buckets also mean the effective limit is replica-count times 100 req/s and
    varies with how the load balancer spreads a burst, so the same CI fleet passes one minute and trips the next. That non-determinism is the incident nobody can reproduce.
  evidence: 'In-memory state does not survive restart; limits reset on deploy.

    '
  ask: 'Two things: state the replica count so the real ceiling is known, and put a deploy freeze on this service from May 8 through May 15 with a named owner who can approve exceptions. The freeze is the
    only mitigation the plan''s own risk statement admits to needing.'
  severity: major
  category: rollback
  id: sre-38a18709
- target: '## Approach'
  claim: Not one metric, alert, dashboard, runbook, or pager rotation is named. On May 7 the first signal that the limiter is misbehaving will be a customer ticket or the Acme onboarding team on Slack.
    The plan also skips the integration test for the exact failure mode it identified in Risks, and the only gate is unit tests on the arithmetic.
  evidence: 'for the deploy-reset behavior (too much setup cost for a one-off

    '
  ask: 'Before the May 7 train: emit `quota.429.count{tenant}` and `quota.bucket.remaining{tenant}`, alert on 429 rate for the Acme tenant above zero during May 8-15, and write the runbook page that says
    ''if this fires, set the kill switch, then check replica count''. Name the rotation that owns `src/api/middleware.ts`.'
  severity: major
  category: observability
  id: sre-ec92e491
- target: '## Approach'
  claim: '''Regular CI gate'' is the only deploy control, and a one-off feature that ships to every tenant unflagged is not a one-off in production. The setup cost being avoided here is the cost of finding
    out on May 14 instead of May 6.'
  evidence: 'Ship behind the regular CI gate.

    '
  ask: Deploy to staging on the May 7 train first and replay one hour of Acme's recorded CI traffic against it, counting 429s. That is the integration test the plan declined, and it costs less than one
    rehearsal outage.
  severity: minor
  category: testing
  id: sre-f7a6fc92
dropped_findings: []
---

## Summary

This plan ships a global behaviour change to every tenant with no way to
turn it off short of a revert on a release train, and it never states how
long that revert takes. That is the 3am scenario: 429s across the fleet,
an on-call with nothing to flip, and a customer who finds out before we
do because no metric or alert exists. The 100/600 constants have no
traffic baseline behind them, so nobody can say how many tenants they
throttle on May 7, and Acme's own burst size is missing, so nobody can say
whether the limiter fixes the demo or just changes the 502s to 429s.

The Risks section correctly names the deploy-week incident and then
declines both the integration test and any deploy freeze. The fixes are
small: a request-time kill switch, fail-open around the middleware, a
per-tenant 429 metric with an alert on Acme, a named rotation, and a
freeze from May 8 to May 15. Without those the demo depends on nothing
going wrong for eight days in a code path that has never seen production
traffic.
