---
persona: air-gap-reviewer
artifact_sha256: a04ccbc9d48104540af51632083951f17719b8cc8bddb2eea1ce4f08e1e7566e
findings:
- id: air-gap-reviewer-7306511e
  target: '## Context'
  claim: Every one of the 50k daily jobs terminates in an outbound mail call, and the RFC never names the mail endpoint; if the worker is written against SES (`email.<region>.amazonaws.com`) or a SaaS provider
    API, a self-hosted customer whose egress firewall permits only an internal SMTP relay will dead-letter the entire day's batch on the first run.
  evidence: 'We need to run ~50k email-send jobs/day, triggered by user actions and by a

    nightly batch.

    '
  ask: 'Name the mail transport in the RFC and make it a deployment-time setting: SMTP host/port/TLS from config, with the SaaS deployment pointing at the provider and the self-hosted chart defaulting to
    a customer-supplied relay. State explicitly that no direct provider SDK call is permitted in the worker.'
  severity: major
  category: egress
- id: air-gap-reviewer-11c2bd53
  target: '## Proposal'
  claim: There is no existing Redis cluster in a single-tenant self-hosted install; the proposal's cost argument is SaaS-only, and the moment this ships to a customer the chart has to carry a Redis image
    whose registry, tag, and digest the RFC does not name, which means an unmirrored `docker.io/library/redis` pull that fails behind the customer's egress deny.
  evidence: 'Go with Redis + BullMQ. Reuses existing infra. Team already knows the stack.

    '
  ask: Add a deployment-mode row to the options table. For self-hosted, declare that the chart ships Redis as a subchart pinned by digest under a `global.imageRegistry` override, and state the BullMQ npm
    dependency as an exact version so the customer's mirrored lockfile resolves without reaching `registry.npmjs.org`.
  severity: major
  category: air-gap
- id: air-gap-reviewer-b463d561
  target: '## Options considered'
  claim: SQS only exists at `sqs.<region>.amazonaws.com`; it is disqualified outright for any customer cluster with no route to AWS, yet the RFC rejects it on cost and familiarity alone, so the next engineer
    who reopens this RFC when Redis durability bites will re-pick SQS with no record that it strands the self-hosted install.
  evidence: '3. AWS SQS — managed, pay-per-message.

    '
  ask: 'Record the actual disqualifier next to option 3: not reachable from a self-hosted deployment without public AWS egress. If SQS is ever wanted for SaaS, the RFC must pair it with a self-hosted backend
    behind the same queue interface, and say so now.'
  severity: minor
  category: cloud-managed-service
- id: air-gap-reviewer-a9511435
  target: '## Open questions'
  claim: 'The retention question is sharper on a customer''s box than on ours: email bodies parked in a Redis the customer operates means their PII sits in a datastore we ship, on their disk, with an RDB/AOF
    persistence default the RFC has not chosen, and their compliance team, not ours, has to answer for it.'
  evidence: '- Retention / PII: email bodies sit in Redis until processed — acceptable?

    '
  ask: 'Decide the payload shape in the RFC: enqueue a reference (template id + recipient id) and render at send time, so the queue never holds a body. If bodies must be queued, set the Redis persistence
    mode and a hard job TTL, and name them as chart values the customer can see.'
  severity: minor
  category: data-residency
dropped_findings: []
---

## Summary

The chosen path is the one that can run inside a customer's firewall, so nothing here is a blocker, but the RFC reasons entirely from the SaaS cluster. "Reuses existing infra" is only true where we run Redis already; a self-hosted install gets Redis from an image we have not named, from a registry we have not mirrored, and BullMQ from an npm range we have not pinned. The bigger gap is the workload itself: 50k email sends a day is 50k outbound connections, and the RFC never says to what. Written against a provider SDK, that worker dead-letters everything on the first air-gapped run; written against a configurable SMTP relay, it is fine. The RFC should pick before the code does.

Option 3 deserves an explicit disqualifier so it does not get resurrected when the Redis-durability question is answered badly. No cross-file scan is needed for an RFC this size; the gaps are all absences in the text, not hidden references.
