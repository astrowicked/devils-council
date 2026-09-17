---
persona: finops-auditor
run_id: 20260916T205340Z-05-clean-rfc
artifact_sha256: a04ccbc9d48104540af51632083951f17719b8cc8bddb2eea1ce4f08e1e7566e
findings:
- id: finops-auditor-a787bc51
  target: '## Open questions (INPUT.md:18)'
  claim: The Proposal picks Redis on a cost argument ('reuses existing infra') while line 18 admits the number was never run; at 50k jobs/day the dismissed SQS option is roughly $1.40/month — 1.5M jobs
    x 3 requests (send, receive, delete) = 4.5M requests, first 1M free, remaining 3.5M at $0.40 per million — and even at the 256KB payload ceiling billed in 64KB chunks it stays under $6/month.
  evidence: 'Cost estimate at 50k/day was not computed.

    '
  ask: 'Put both numbers in the Options table before the decision: SQS at $1.40-$5.60/month (aws.amazon.com/sqs/pricing, standard queue, us-east-1) versus Redis as the marginal memory and replica node this
    workload adds to the existing cluster. If Redis still wins, it wins on operations and team familiarity, not on cost — rewrite the Proposal to say that and drop ''reuses existing infra'' as a justification
    until it has a dollar figure attached.'
  severity: major
  category: cost
- id: finops-auditor-0fa1e8d8
  target: '## Open questions (INPUT.md:19)'
  claim: '''Until processed'' is not how BullMQ behaves — completed and failed jobs stay in Redis indefinitely unless removeOnComplete/removeOnFail are set, so with email bodies in the job payload the queue
    is a write-only log: at 20KB per body, 50k/day is ~1GB/day before hash and index overhead, which fills a 13 GiB cache.r7g.large in under two weeks and forces a node-size step of roughly $160/month per
    node at on-demand list price (doubled with a replica).'
  evidence: 'email bodies sit in Redis until processed

    '
  ask: 'Set removeOnComplete: { age, count } and removeOnFail: { age } in the queue''s defaultJobOptions, and put a body reference (S3 key or DB row id) in the job instead of the body itself — the queue
    then holds a few hundred bytes per job and the retention/PII question mostly answers itself. Then state the steady-state Redis footprint in MB in the RFC, derived from the actual average body size,
    not a guess.'
  severity: major
  category: unbounded-growth
- id: finops-auditor-f8779fa7
  target: '## Open questions (INPUT.md:16)'
  claim: The only real answer to 'what happens if Redis fails' is a Multi-AZ replica, which is a second node billed at the same hourly rate as the primary — that doubles the cluster's line item and is the
    actual cost of choosing BullMQ, yet the RFC books it as $0 under 'reuses existing infra'.
  evidence: 'What happens if Redis fails? (BullMQ has no cross-Redis replication.)

    '
  ask: Name the existing cluster's node type, node count, current memory utilization, and whether a replica already exists. If it does, the marginal cost is memory headroom for the nightly batch enqueue
    spike only; if it does not, put the replica node's monthly price (node hourly rate x 730) in the RFC as a cost this proposal introduces, and compare it against the ~$2/month SQS figure it was chosen
    over.
  severity: minor
  category: cost
dropped_findings: []
---

## Summary

Three cost leaks, all traceable to the same line: "Cost estimate at 50k/day was not computed." The RFC chooses on cost grounds without a number, and the number is unflattering — 50k jobs/day is 1.5M/month, which on SQS standard is about $1.40 to $6 per month depending on payload size, so "pay-per-message" is not the scary column the Options list makes it look like. Redis is not free either: the nightly batch plus BullMQ's default of keeping every completed job means memory grows without bound until someone sets removeOnComplete, and the Redis-failure question resolves to a replica node that doubles the cluster's hourly line item. None of this is a blocker — the workload is small and a correctly configured BullMQ queue holding job references instead of bodies costs a rounding error in memory.

Two numbers the artifact refuses to put next to the resource, and which I cannot produce from INPUT.md alone: the existing Redis cluster's node type, count, and current memory utilization, and the average email body size in KB. Every dollar figure above is a list-price estimate that those two inputs would turn into a real bill; the Council Chair should route them to whoever owns the Redis cluster.
