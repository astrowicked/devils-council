---
persona: staff-engineer
artifact_sha256: a04ccbc9d48104540af51632083951f17719b8cc8bddb2eea1ce4f08e1e7566e
findings:
- target: '## Options considered'
  claim: 'The proposal''s only stated merit is reuse of a Redis cluster the RFC never characterizes. A cluster provisioned as a cache (LRU eviction, no AOF) will evict or drop queued jobs under memory pressure,
    and the first open question already concedes BullMQ cannot survive a Redis loss. If the existing cluster is a cache, ''reuses existing infra'' is false: you need a second, persistence-configured Redis,
    and the one advantage over SQS disappears.'
  evidence: 'runs in our existing Redis cluster

    '
  ask: State the eviction policy and persistence mode of the cluster you intend to reuse. If it is a cache, either drop the reuse claim and price the dedicated Redis, or pick SQS, which needs neither.
  severity: major
  category: correctness
  id: staff-engineer-f4df3a4e
- target: '## Open questions'
  claim: Storing rendered email bodies in the queue is the design choice that creates the PII question, the Redis memory footprint, and most of the durability blast radius. Queue a reference (recipient
    id, template id, render params) and render at send time; the body never touches Redis and this open question is deleted rather than answered.
  evidence: 'email bodies sit in Redis until processed

    '
  ask: Change the job payload to a reference, not a rendered body, and remove the retention/PII question from the RFC.
  severity: major
  category: complexity
  id: staff-engineer-309c137d
- target: '## Open questions'
  claim: 50k jobs/day is ~1.5M messages/month, which is under a dollar on SQS's published per-request pricing and zero incremental spend on Redis you already run. Cost does not discriminate between any
    of the three options at this volume, so leaving it open pretends a decision axis exists where none does.
  evidence: 'Cost estimate at 50k/day was not computed.

    '
  ask: Do the one-line arithmetic in the RFC and close the question; the axes that actually separate the options are durability and PII, and both are still parked.
  severity: minor
  category: complexity
  id: staff-engineer-4334d66e
- target: '## Options considered'
  claim: Option 2 is 'build our own queue on Postgres' and the RFC lists it without rejecting it. LISTEN/NOTIFY drops notifications when no listener is connected and gives you no retry, no dead-letter,
    and no visibility timeout for free; every one of those is code you would write and own. It should be struck with a reason, not left standing as a considered alternative.
  evidence: 'PostgreSQL `LISTEN/NOTIFY` + a custom worker.

    '
  ask: Write the one-sentence rejection for option 2 (you would be authoring retry, DLQ, and visibility-timeout semantics) so the RFC records a two-way choice between BullMQ and SQS.
  severity: minor
  category: complexity
  id: staff-engineer-dfd8fdbc
dropped_findings: []
---

## Summary

At 0.6 jobs/second, throughput and cost separate none of these options; the RFC picks Redis on "reuses existing infra" while the two axes that actually distinguish BullMQ from SQS, durability under Redis loss and PII in the payload, are parked under Open questions. The reuse claim only holds if the existing cluster is configured for persistence rather than caching, and the RFC does not say which. The PII question is best deleted by changing the payload to a reference instead of a rendered body; the cost question is best deleted by arithmetic. Option 2 is a hand-rolled queue and should be struck with a reason.
