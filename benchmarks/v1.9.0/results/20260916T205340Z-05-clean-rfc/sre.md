---
persona: sre
artifact_sha256: a04ccbc9d48104540af51632083951f17719b8cc8bddb2eea1ce4f08e1e7566e
findings:
- target: '## Options considered'
  claim: Putting a durable job queue into a Redis cluster that already exists as a cache is the 3am scenario, not a convenience. If that cluster runs any `maxmemory-policy` other than `noeviction`, the
    nightly enqueue pushes memory past the limit and Redis silently evicts queued jobs; queue depth drops, nothing pages, and the customer is the one who notices the missing email. BullMQ's own requirement
    is `noeviction` plus persistence, and the RFC does not say what the existing cluster runs.
  evidence: 'Redis + BullMQ — simple, runs in our existing Redis cluster.

    '
  ask: 'State the existing cluster''s `maxmemory-policy`, `maxmemory`, and whether AOF is on. If it is a cache today, the answer is a dedicated Redis (or at minimum a dedicated DB with `noeviction`), and
    the RFC needs the number: peak queued bytes at the nightly batch against the memory headroom that cluster has left after its current tenants.'
  severity: major
  category: blast-radius
  id: sre-3c0a892b
- target: '## Open questions'
  claim: 'The ''What happens if Redis fails?'' line is the whole reliability story and it is parked as a question after the decision was made. Concretely: a Redis restart without AOF loses every waiting
    and active job; a Redis outage makes every user action that enqueues an email either fail the request or drop the email, with no fallback path named. There is no failover topology, no runbook, and no
    rotation named for ''queue is down''.'
  evidence: 'What happens if Redis fails? (BullMQ has no cross-Redis replication.)

    '
  ask: 'Answer it before accepting the proposal. I want: (a) the persistence mode and the worst-case job loss window in seconds on a restart, (b) whether producers block, fail, or buffer when Redis is unreachable,
    and (c) the pager rotation and runbook link for ''BullMQ cannot reach Redis''. If (b) is ''the user request 500s'', that is a customer-visible outage of the primary product on a cache dependency.'
  severity: major
  category: observability
  id: sre-cfd61c07
- target: '## Context'
  claim: 'One 50k/day number hides two workloads with opposite shapes. The nightly batch lands as a spike; user-triggered sends (password reset, invite) need the 2m p99. With a single queue, every user
    email enqueued during the batch drain waits behind the batch. Example: if 40k of the 50k are the batch and workers sustain 50 sends/s (typical ESP rate limit territory), the drain is ~13 minutes, and
    every user-triggered email in that window blows the 2m p99. That is a nightly, scheduled SLO breach.'
  evidence: 'nightly batch. Latency under 2m p99 is acceptable.

    '
  ask: Split the 50k into batch vs interactive, state the worker concurrency and the email provider's rate limit, and compute the drain time. Then either run two queues (interactive workers never pick up
    batch jobs) or use BullMQ priorities with the drain math shown. Also say which of the two the 2m p99 applies to; if it is both, the batch needs to be paced, not dumped.
  severity: major
  category: capacity
  id: sre-958ffdda
- target: '## Open questions'
  claim: 'Without a queue-age alert, the first signal that sends have stalled is a support ticket. Queue depth alone is the wrong metric: depth is legitimately high during the nightly batch, so a depth
    alarm either pages every night or gets tuned until it never fires. The metric that maps to the SLO is age of the oldest waiting job, and the RFC names neither a metric nor an owner.'
  evidence: 'How do we monitor queue depth and dead-lettered jobs?

    '
  ask: Emit per-queue `bullmq_oldest_waiting_job_age_seconds`, `bullmq_failed_total`, and `bullmq_stalled_total`. Page on oldest-waiting-age > 120s for the interactive queue (that is the p99 you wrote down),
    ticket on failed-set growth. Name the rotation that receives the page and link the runbook for 'queue draining slower than enqueue'.
  severity: major
  category: observability
  id: sre-74fc7366
- target: '## Open questions'
  claim: 'The PII line understates the retention problem. BullMQ''s defaults keep completed and failed jobs in Redis indefinitely (`removeOnComplete` / `removeOnFail` default to keeping them). With email
    bodies in the payload, that is a memory leak on a timer: at 50k/day and ~20KB per job, roughly 1GB/day of completed-job payload accumulates until Redis hits `maxmemory`, and the failure mode is finding
    1. This is the specific unbounded operation in this design.'
  evidence: 'email bodies sit in Redis until processed

    '
  ask: 'Set `removeOnComplete` and `removeOnFail` to bounded counts or ages, and state them in the RFC. Better: enqueue a reference (template id + recipient id) and render the body in the worker, so no
    email body ever lands in Redis and the PII question answers itself. Give the resulting steady-state Redis footprint in MB.'
  severity: major
  category: data-retention
  id: sre-103de250
- target: '## Proposal'
  claim: 'There is no deployment or rollback story. The concrete 3am case: a worker deploy or crash mid-send leaves jobs in the active set; after BullMQ''s stall timeout (default 30s lock) another worker
    picks them up and sends the same email again. Roll back the worker image and the same thing happens to every in-flight job. Nothing in the RFC says whether a send is idempotent at the provider, and
    the customer notices duplicates before we do.'
  evidence: 'Go with Redis + BullMQ. Reuses existing infra. Team already knows the stack.

    '
  ask: 'Add an idempotency key per job passed through to the email provider, and specify graceful shutdown (`worker.close()` draining active jobs, with a terminationGracePeriod longer than the longest send).
    State the rollback: worker image rollback is safe only if the job payload schema is backward compatible; say who checks that and how the in-flight jobs from the new version are handled by the old one.'
  severity: major
  category: rollback
  id: sre-228a7cd8
dropped_findings: []
---

## Summary

The proposal picks the option and then lists the reliability design as open questions, so the operational story is currently: a durable queue on a shared cache with unknown eviction policy, no persistence statement, no failover, no metric, no owner, no rollback. The two wake-ups I can already name are the nightly batch (drains slow enough to break the 2m p99 for every user-triggered email behind it, and pushes a shared Redis toward `maxmemory`) and BullMQ's retain-everything defaults with email bodies in the payload, which turns 50k/day into a memory leak that ends in silent eviction. Both have numbers the author can compute today: batch size, worker send rate, provider rate limit, bytes per job, cluster headroom.

None of this argues against Redis + BullMQ as a choice; it argues against accepting the RFC before the Redis it runs on is specified (dedicated, `noeviction`, AOF), the interactive and batch traffic are separated with the drain math shown, oldest-job-age is the paging metric with a named rotation, and duplicate-send on worker restart is closed with an idempotency key.
