---
persona: devils-advocate
run_id: 20260916T205340Z-05-clean-rfc
artifact_sha256: a04ccbc9d48104540af51632083951f17719b8cc8bddb2eea1ce4f08e1e7566e
findings:
- id: devils-advocate-3378d828
  target: '## Proposal'
  claim: The Proposal counts the existing Redis cluster as a pure benefit while the first Open question names that same cluster as the single point of failure; the artifact assumes a cache-tier Redis is
    fit for durable queue duty (persistence on, no eviction of job keys, capacity headroom) and never states any of those properties.
  evidence: 'Go with Redis + BullMQ. Reuses existing infra. Team already knows the stack.

    '
  ask: State the existing cluster's maxmemory-policy, persistence mode (RDB/AOF/none), and whether it is shared with cache traffic. If any of those must change for BullMQ to hold jobs safely, 'reuses existing
    infra' is a migration of a shared dependency, not a reuse, and the comparison against SQS has to be re-run with that cost on the Redis side.
  severity: major
  category: unexamined-framing
- id: devils-advocate-c5027327
  target: '## Context'
  claim: The Context sizes the system on a daily average, but the same sentence says a nightly batch is one of the two triggers; a batch is a burst, and a 2m p99 against a burst is a peak-throughput requirement
    the daily figure hides, so every option is being compared on a number that does not describe the load.
  evidence: 'We need to run ~50k email-send jobs/day, triggered by user actions and by a

    nightly batch. Latency under 2m p99 is acceptable.

    '
  ask: 'Split the figure: user-triggered jobs/hour at peak, and batch size plus the window it must drain in. Derive the jobs/sec the 2m p99 implies for the batch and put that number in the Context. If the
    batch is most of the 50k, the queue is sized by the batch and ''per day'' is the wrong unit.'
  severity: major
  category: unexamined-framing
- id: devils-advocate-d5bf114b
  target: '## Context'
  claim: The only stated requirement, 2m p99, is met by all three options, so it eliminates nothing; the decision therefore rests entirely on the two undefended sentences in the Proposal, and the artifact
    never names the requirement that actually rules out PostgreSQL or SQS.
  evidence: 'Latency under 2m p99 is acceptable.

    '
  ask: Name the requirement that eliminates options 2 and 3. If it is 'no new managed service' or 'no new dependency', write that as a constraint in Context with its source. If no such requirement exists,
    the Options section is decoration and the RFC should say the choice is a preference.
  severity: minor
  category: unexamined-framing
- id: devils-advocate-7ba1fb3f
  target: '## Proposal'
  claim: Knowing Redis is not knowing BullMQ; the artifact's own second Open question asks how to see queue depth and dead-lettered jobs, which is the question a team that has operated BullMQ would already
    have answered, so the familiarity claim covers the storage layer and not the queue semantics (stalled-job detection, lock renewal, concurrency, retry backoff) that decide whether email sends duplicate
    or vanish.
  evidence: 'Team already knows the stack.

    '
  ask: Name who on the team has run BullMQ in production and for how long. If the answer is nobody, downgrade the sentence to 'team knows Redis' and record BullMQ operational learning as a cost of option
    1, the same way a new managed service would be recorded as a cost of option 3.
  severity: minor
  category: unexamined-framing
- id: devils-advocate-eff4e65b
  target: '## Options considered'
  claim: The one attribute recorded against SQS is its pricing model, while the Open questions admit the cost was never computed; the artifact assumes pay-per-message is a mark against SQS and reuse is
    free, and defends neither half of that assumption.
  evidence: '3. AWS SQS — managed, pay-per-message.

    '
  ask: Compute the SQS figure at the stated volume (1.5M messages/month is inside the SQS free tier as of the artifact's own load number) and the Redis figure including any persistence or HA change from
    the first finding. Put both in the Options table. If SQS is cheaper, 'pay-per-message' stops being a con and the Proposal needs a different reason.
  severity: minor
  category: cost
dropped_findings: []
---

## Summary

Five premises hold this RFC up and none is defended in it. The sharpest is that the Proposal's chief benefit and the Open questions' chief risk are the same object: the existing Redis cluster. The artifact scores it once as "reuses existing infra" and once as "what happens if Redis fails" without asking whether a cache-tier cluster has the persistence and eviction settings a durable queue requires. Second, the Context sizes on a daily average while naming a nightly batch as a trigger, so the 2m p99 is really a burst-throughput requirement that "per day" hides. The remaining three are smaller: the only stated requirement fails to discriminate between the options, "knows the stack" covers Redis but not BullMQ's queue semantics (the Open questions prove that), and SQS is marked down for a price the artifact admits it never computed.

I checked the Open questions section for circular mitigation and found none; the RFC leaves its risks open rather than restating them as solved, which is to its credit. The Redis choice may still be correct. The reader cannot tell from this document, because the two sentences that carry the decision are asserted rather than argued.
