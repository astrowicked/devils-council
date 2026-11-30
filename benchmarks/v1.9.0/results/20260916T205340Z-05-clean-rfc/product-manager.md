---
persona: product-manager
artifact_sha256: a04ccbc9d48104540af51632083951f17719b8cc8bddb2eea1ce4f08e1e7566e
findings:
- id: product-manager-20b6b686
  target: '## Context'
  claim: 'The whole RFC rests on two numbers with no owner: 50k jobs/day and a 2m p99 that is ''acceptable'' to nobody named. There is no ticket, no product owner for the email sends, and no statement of
    whether 50k is measured from a current sender or guessed for one that does not exist yet.'
  evidence: 'We need to run ~50k email-send jobs/day, triggered by user actions and by a

    nightly batch. Latency under 2m p99 is acceptable.

    '
  ask: Name the requester and link the ticket. State where 50k/day came from (current send logs, a growth model, a contract) and who signed the 2m p99 as acceptable, because the party who owns the user-action
    emails (password resets? receipts?) is the one who gets the complaint when a p99 of 2m arrives at their inbox.
  severity: major
  category: business-alignment
- id: product-manager-38b659b9
  target: '## Proposal'
  claim: The only justification offered is team familiarity, which is an engineering-convenience argument wearing a decision's clothes; the stakeholder who notices this change without asking for it is whoever
    already runs workloads on 'our existing Redis cluster', and they are not consulted anywhere in the document.
  evidence: 'Go with Redis + BullMQ. Reuses existing infra. Team already knows the stack.

    '
  ask: Name the owner of the existing Redis cluster and record their sign-off on 50k email payloads/day landing in it. If the answer is 'same team', say so; if it is another team, this RFC is a shared-infrastructure
    change and they are a reviewer, not a bystander.
  severity: major
  category: business-alignment
- id: product-manager-eabed2ba
  target: '## Open questions'
  claim: The PII question is phrased as 'acceptable?' with no addressee, yet the proposal section already commits to the option that creates the exposure; a privacy decision cannot be an open question owned
    by the engineer who wrote the RFC.
  evidence: '- Retention / PII: email bodies sit in Redis until processed — acceptable?

    '
  ask: Assign this to a named privacy, legal, or security owner and hold the decision until they answer. Either write the answer into the Proposal section (with who said it) or reorder the RFC so the proposal
    is contingent on it.
  severity: major
  category: business-alignment
- id: product-manager-6edd417f
  target: '## Options considered'
  claim: SQS is dismissed and BullMQ chosen without the cost estimate the RFC admits it never computed, so whoever owns the infrastructure budget has been decided for without being asked.
  evidence: '- Cost estimate at 50k/day was not computed.

    '
  ask: Compute the monthly cost of all three options at 50k/day and name the budget owner who accepts the winner. A one-line table is enough; the point is that a person, not a preference, closes the comparison.
  severity: minor
  category: cost
dropped_findings: []
---

## Summary

This RFC picks a queue before it names a single person who asked for one. The context section states demand (50k/day) and a latency budget (2m p99) as facts, but neither has a source, a ticket, or an owner; the proposal justifies itself by team comfort; and the two decisions that actually belong to someone else, PII sitting in a shared Redis and the untouched cost comparison, are parked as open questions with no addressee. None of this is irreversible before landing, so nothing here is a blocker, but as written this is an engineering preference, and the people who will notice it first (the Redis cluster's current tenants, whoever owns the transactional emails, and whoever answers for retained PII) are absent from the document.
