---
persona: staff-engineer
artifact_sha256: 2c666cf6eaf5385756910c3c9819dda3412c919d7af2b8d4b387ee51e1e8ac98
findings:
- target: '### Task 2: Template Engine'
  claim: The notifications are password changes, billing updates and security alerts. Nobody A/B tests a password-change email for statistical significance, there are no legacy Liquid templates because
    the Context says notifications are rendered inline today, and a dependency graph with cascade invalidation exists to serve a template estate that does not exist yet. Six of the nine bullets have zero
    callers.
  evidence: 'A/B testing framework for template variants with statistical significance tracking

    '
  ask: Cut Task 2 to Handlebars plus per-locale variants plus the three helpers, templates checked into the repo. Drop Liquid, the preview API, the A/B framework and the dependency graph; re-add any one
    of them when a named template author files the request. That also makes the Week 1-2 line for Tasks 1-3 plausible.
  severity: major
  category: complexity
  id: staff-engineer-231570ce
- target: '### Task 6: Multi-Region Active-Active Deployment'
  claim: 'The stated problem is p99 spikes from inline sends. Nothing in Context asks for a second region, and active-active Postgres with conflict resolution plus MirrorMaker plus Redis Enterprise is the
    most expensive shape a queue consumer can take. It also breaks the plan''s own dedup: the SET NX key is per-region until Redis replication catches up, so two consumers can each win the race and both
    send.'
  evidence: 'PostgreSQL logical replication with conflict resolution

    '
  ask: Delete Task 6. Ship one region; Kafka retention is the recovery story. Earn the second region with a named RTO/RPO requirement from whoever owns the platform's DR policy, and design dedup for it
    at that point rather than bolting it on in week 4.
  severity: major
  category: complexity
  id: staff-engineer-b3f90127
- target: '## Success Criteria'
  claim: The plan throttles SES at 14/sec in Task 3 and then promises 10,000/sec sustained. At those two numbers the email backlog grows by ~9,986 per second and the 30s p99 is dead within the first second
    of load. The 10k figure has no source; Context describes account events, which is orders of magnitude below that.
  evidence: 'Support 10,000 notifications/second sustained throughput

    '
  ask: Replace 10,000/sec with the measured current event rate from the API servers (the inline sends you are removing are countable today), then check that number against the real SES sending quota for
    the account instead of the 14/sec sandbox default.
  severity: major
  category: correctness
  id: staff-engineer-fc10db20
- target: '## Success Criteria'
  claim: Exactly-once across an external HTTP side effect is not a thing this design can deliver. A crash between the Twilio call returning and the offset commit re-delivers the event; if SET NX runs before
    the send, a failed send is never retried; if it runs after, the window is open. SES exposes no idempotency key, so the provider cannot dedup for you either.
  evidence: 'Zero duplicate deliveries (exactly-once semantics)

    '
  ask: Rewrite the criterion as at-least-once with a measured duplicate rate target (e.g. below the rate you observe today with inline sends), and state which channels get provider-side idempotency and
    which get best-effort Redis dedup. Retitle Task 1 to match.
  severity: major
  category: correctness
  id: staff-engineer-280e078d
- target: '## Architecture'
  claim: Five stateful dependencies for a service whose state is 'was event X delivered'. Redis is doing four jobs (dedup, rate limit, template cache, preference cache); Postgres already holds delivery
    state and preferences and a unique index on event_id gives you dedup for free at account-event volume. S3 plus S3 event notifications plus a Redis compile cache is a slower, less auditable replacement
    for `git commit`.
  evidence: 'Template compilation cache in Redis (invalidated on S3 event notification)

    '
  ask: Templates in the repo, dedup as a unique constraint in Postgres, rate limits in-process per consumer. Drop S3 and Redis from the diagram until a load test names the hot path that needs them.
  severity: major
  category: complexity
  id: staff-engineer-fbd4d291
- target: '## Risks & Mitigations'
  claim: 'Every mitigation names a component instead of an action, and this one is false on its face: Twilio is throttled at 1/sec per number, and the number of numbers is unbounded, so the rate limiter
    puts no ceiling on SMS spend.'
  evidence: 'Rate limiting prevents this

    '
  ask: 'Put a daily SMS spend cap in dollars in the plan, enforced in the service, with the owner who approves raising it. Do the same rewrite for the other four rows: each mitigation should be a verb someone
    performs, not a noun that exists.'
  severity: minor
  category: correctness
  id: staff-engineer-d080992b
dropped_findings: []
---

## Summary

Strip this to what the Context asks for and you have a Kafka consumer, a Handlebars renderer with templates in the repo, four channel adapters with backoff, and Postgres. That is a two-week service. The plan instead ships an A/B-testing template platform, a five-store architecture, and active-active across two continents in week 4, for password-change emails. None of those three has a caller named anywhere in the document.

The two correctness holes are self-inflicted by the same over-reach: the 10k/sec target contradicts the plan's own 14/sec SES throttle, and "exactly-once" is unachievable across Twilio and SES no matter how many regions the Redis dedup key is replicated to. Fix the success criteria first, then most of Tasks 2 and 6 fall away on their own.
