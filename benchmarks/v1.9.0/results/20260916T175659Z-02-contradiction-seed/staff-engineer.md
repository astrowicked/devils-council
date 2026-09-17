---
persona: staff-engineer
artifact_sha256: 304ef5895a8a1f04329f98f9c0627e1764401b7fa9812d77fb7f6a5ce6a3af88
run_id: 20260916T175659Z-02-contradiction-seed
findings:
- id: staff-engineer-758a1994
  target: '## Proposal'
  claim: 'The limiter does not fix the problem in Context: the CI fleet and the demo client are the same tenant, so a bucket keyed by tenant id turns the demo''s 502 into a 429 and the demo still stalls
    on a rate limit.'
  evidence: 'their internal CI fleet can exceed our per-tenant soft quota and produce

    '
  ask: 'Name the cheapest change that keeps the demo green: raise Acme''s soft quota for May 8-15 (config, zero code), or key the bucket on something that separates the CI fleet from the demo client and
    say what that key is. As written, build nothing.'
  severity: blocker
  category: correctness
- id: staff-engineer-d3fdeee3
  target: '## Proposal'
  claim: The bucket numbers have no source; the plan never states the burst that broke the dry-run, so 600 req/min may sit below the soft quota that already produced 502s.
  evidence: 'Default bucket: 100 req/sec burst, 600 req/min sustained.

    '
  ask: Put Acme's measured dry-run burst rate in this document and derive the numbers from it. A limit with no measurement behind it is a guess shipped to every tenant.
  severity: major
  category: correctness
- id: staff-engineer-40a91c6b
  target: '## Approach'
  claim: A 'one-off' that ships on by default to every tenant with no removal date is a product feature wearing a one-off's test budget.
  evidence: '(too much setup cost for a one-off

    '
  ask: Pick one. If it is a one-off for Acme's window, scope it to Acme and give it a delete date after May 15. If it stays on for all tenants, drop the one-off framing and fund the test.
  severity: major
  category: complexity
- id: staff-engineer-b8c60143
  target: '## Risks'
  claim: The Risks section names a May 14 deploy as the thing that kills the rehearsal, and the plan neither freezes deploys for the window nor states how long a revert through the release train takes.
  evidence: 'deploy at 9am PT on May 14 would not only cause a paging incident

    '
  ask: Add a change freeze on this middleware's path from May 8 through May 15. That is the zero-code kill switch and it makes the flag/switch/rollout debate moot. If a freeze is impossible, state the revert
    latency of the May 7 train so the reader can judge whether 'No kill switch' costs anything.
  severity: major
  category: blast-radius
dropped_findings: []
---

## Summary

The plan builds a hard limiter to solve a burst problem it will not solve: both the CI fleet and the live demo present the same tenant id, so the bucket throttles the demo alongside the noise and swaps a 502 for a 429. The cheapest fix for a one-customer, one-week window is a quota bump in config, not new middleware in every tenant's request path. The rest follows from that: the bucket numbers have no measurement behind them, the "one-off" framing buys a skipped test while the feature ships on by default for everyone, and the risk the author already wrote down (a deploy inside the demo window) has a zero-code mitigation, a change freeze, that the plan never mentions.

I have no objection to landing unflagged. I object to landing the wrong thing.
