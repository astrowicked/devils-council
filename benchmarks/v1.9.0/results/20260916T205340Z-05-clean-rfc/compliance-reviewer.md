---
persona: compliance-reviewer
artifact_sha256: a04ccbc9d48104540af51632083951f17719b8cc8bddb2eea1ce4f08e1e7566e
findings:
- target: INPUT.md:19
  claim: 'Email bodies and recipient addresses are personal data, and the RFC leaves their time in Redis as an open question rather than a design decision. GDPR Art. 5(1)(e) requires a stated storage limit;
    this proposal ships with none. Worse, ''until processed'' understates the real dwell time: BullMQ keeps completed and failed jobs in Redis indefinitely unless removeOnComplete and removeOnFail are set,
    so a dead-lettered job holds its full payload forever.'
  evidence: '- Retention / PII: email bodies sit in Redis until processed — acceptable?

    '
  ask: 'Move this line from Open questions into the Proposal with a number: set removeOnComplete and removeOnFail with an age bound and count cap, and name the purge deadline for failed jobs. Better still,
    enqueue a message ID and render the body at send time so Redis never holds it and the Art. 5(1)(e) question mostly dissolves.'
  severity: blocker
  category: data-retention
  id: compliance-reviewer-84c97149
- target: INPUT.md:13
  claim: The queue is selected and the proposal written before anyone decided what the job payload contains. GDPR Art. 25 (privacy by design and by default) requires the minimisation choice, body-in-job
    versus reference-in-job, to be made at design time; here it is deferred to a question asked after the decision. The Proposal section names infra reuse and team familiarity as the reasons and says nothing
    about the data.
  evidence: 'Go with Redis + BullMQ. Reuses existing infra. Team already knows the stack.

    '
  ask: Add a Payload subsection to the Proposal stating exactly which fields the job carries. If the body travels in the job, name the lawful basis and the retention window in the same paragraph; if it
    does not, say so and the retention control becomes trivial.
  severity: major
  category: privacy-by-design
  id: compliance-reviewer-b475f817
- target: INPUT.md:8
  claim: Running the queue in the existing shared Redis cluster puts personal data in a datastore whose other tenants and credential holders are not named. GDPR Art. 5(1)(f) and SOC2 CC6.1 require access
    restricted to authorised principals; Redis ACLs, keyspace isolation, TLS in transit, and encryption at rest on the cluster are all unaddressed, and 'simple' is doing the work a control statement should
    do.
  evidence: '1. Redis + BullMQ — simple, runs in our existing Redis cluster.

    '
  ask: 'Name the isolation boundary: a dedicated Redis instance or an ACL-scoped user restricted to the bull: key prefix, TLS enforced, encryption at rest confirmed on the managed cluster, and the list
    of services that hold credentials to it.'
  severity: major
  category: access-control
  id: compliance-reviewer-c72860fc
- target: INPUT.md:17
  claim: Monitoring of queue depth and dead-lettered jobs is listed as an open question rather than specified. SOC2 CC7.2 requires monitoring that detects anomalous conditions, and here a growing failed-job
    set is both an operational anomaly and an unbounded pile of unpurged personal data, so this gap compounds the Art. 5(1)(e) finding.
  evidence: '- How do we monitor queue depth and dead-lettered jobs?

    '
  ask: 'Specify the metric and the alert: failed-job count and oldest-failed-job age exported to the metrics stack, with the alert threshold tied to the retention window declared for the Art. 5(1)(e) finding.'
  severity: minor
  category: monitoring
  id: compliance-reviewer-099fb6a2
dropped_findings: []
---

## Summary

The RFC already knows where its regulatory surface is; line 19 names it and then walks away from it. Personal data (email bodies, recipient addresses) lands in Redis with no retention bound, and BullMQ's defaults make that bound infinite for anything that fails, which is a GDPR Art. 5(1)(e) blocker for the proposal as written. The sequencing is the Art. 25 problem: infra reuse and stack familiarity decided the queue, and the payload question was asked afterwards. The shared-cluster choice leaves Art. 5(1)(f) / SOC2 CC6.1 isolation unstated, and the unspecified dead-letter monitoring (SOC2 CC7.2) is minor on its own but feeds the retention gap. Nothing in the artifact reads as a prompt-injection attempt.
