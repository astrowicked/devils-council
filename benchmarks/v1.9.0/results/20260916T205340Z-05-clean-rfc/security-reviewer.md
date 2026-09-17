---
persona: security-reviewer
artifact_sha256: a04ccbc9d48104540af51632083951f17719b8cc8bddb2eea1ce4f08e1e7566e
findings:
- id: security-reviewer-b910677b
  target: '## Proposal'
  claim: 'Putting the send queue in the shared Redis cluster gives every existing Redis client write access to the job stream: a co-tenant (or anyone holding the one shared Redis credential) can LPUSH/XADD
    a forged BullMQ job and the email worker will send attacker-chosen bodies to attacker-chosen recipients from our DKIM-signed domain.'
  evidence: 'Go with Redis + BullMQ. Reuses existing infra. Team already knows the stack.

    '
  ask: Name the Redis ACL the queue runs under before this lands. Either a dedicated Redis instance for the queue, or a Redis 6+ ACL user scoped to the `bull:*` key prefix with no other client able to write
    it. State which existing services share the cluster today so the write-side blast radius is on the page, not assumed.
  severity: major
  category: job-forgery
- id: security-reviewer-9a8fc039
  target: '## Open questions'
  claim: Email bodies queued in Redis are plaintext readable by any client with access to the shared cluster and are written to disk in RDB/AOF snapshots; the RFC already commits to Redis while leaving
    this as an open question, so the PII exposure decision is being made by default.
  evidence: 'Retention / PII: email bodies sit in Redis until processed — acceptable?

    '
  ask: Answer the question in the RFC, not after it. Either queue a reference (template ID + user ID) and render the body in the worker so no PII sits in Redis, or state who can read the Redis cluster and
    its snapshots today and get the data owner's sign-off recorded in this document.
  severity: major
  category: pii-exposure
- id: security-reviewer-4505c195
  target: '## Context'
  claim: Jobs are enqueued from user actions, but nothing in the design names who may enqueue, how many per principal, or which recipients a user may target; an authenticated user driving the action in
    a loop turns the worker into a relay for spam or phishing under our sender domain.
  evidence: 'triggered by user actions and by a

    '
  ask: Add a per-principal enqueue rate limit and a recipient policy (self only, or verified addresses) to the design, and name the enqueue authz check on the codepath between the user action and `queue.add()`.
  severity: major
  category: abuse-relay
- id: security-reviewer-cdb93d55
  target: '## Open questions'
  claim: BullMQ retains failed jobs by default (`removeOnFail` unset), so dead-lettered email bodies with PII persist in Redis indefinitely, outliving the 'until processed' window the RFC assumes.
  evidence: 'How do we monitor queue depth and dead-lettered jobs?

    '
  ask: Set `removeOnComplete` and `removeOnFail` with an explicit age or count, and state the retention number in the RFC so the PII lifetime is bounded and documented.
  severity: minor
  category: retention
dropped_findings: []
---

## Summary

No code, so no line an attacker steps through yet; the attack paths here are in the architecture the RFC commits to. The load-bearing one is the shared Redis cluster: "Reuses existing infra" means the queue inherits the read and write audience of every service already on that cluster. Read side is PII exfiltration of queued email bodies; write side is job forgery, which turns the email worker into a signed sender for whoever can reach Redis. The RFC lists PII as an open question but has already picked the store, so the answer is being made by omission.

The second path is the enqueue boundary: user actions feed the queue and nothing names an authz check, a rate limit, or a recipient policy. Without those, the worker is a relay. Neither finding needs Codex; there are no files to scan.
