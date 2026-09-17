---
persona: sre
artifact_sha256: 2c666cf6eaf5385756910c3c9819dda3412c919d7af2b8d4b387ee51e1e8ac98
findings:
- id: sre-09befa0d
  target: '## Success Criteria'
  claim: The plan commits to zero duplicates while running two active-active regions with asynchronously replicated Redis and a dedup key that lives in whichever region's Redis saw it first; a MirrorMaker'd
    event consumed in both regions passes SET NX in both and the user gets two SMS. Independently of that, SES and Twilio expose no idempotency key, so a crash between the provider send and the manual offset
    commit is a duplicate by construction. The criterion is unmeetable as written and the on-call will be paged against it.
  evidence: 'Zero duplicate deliveries (exactly-once semantics)

    '
  ask: 'Replace ''zero'' with a measured duplicate rate target derived from a delivery-receipt join on event_id, and state which side of the provider send the SET NX happens on: before it, a crash mid-send
    loses a security alert forever; after it, a crash mid-send double-sends. Pick one, name the number, and drop ''exactly-once'' from the document.'
  severity: blocker
  category: correctness
- id: sre-27b7eff7
  target: '### Task 5: Observability Stack'
  claim: 'At the 10,000/s target a 1000-message DLQ is 100 milliseconds of traffic, so a single bad Handlebars template poisons one notification type and pages within seconds of every template push; meanwhile
    999 stuck password-reset alerts never page at all because the alert is on depth, not age. There is also no runbook for the replay: a DLQ message replayed inside 24h is silently dropped by SET NX, and
    one replayed after 24h is double-sent.'
  evidence: 'PagerDuty integration for DLQ depth > 1000

    '
  ask: Page on DLQ oldest-message age and on DLQ ingress as a ratio of delivery_total, not on a fixed depth. Name the rotation that owns this alert, and write the replay runbook that answers 'what does
    the dedup key do to a replayed message' in both the inside-TTL and past-TTL cases.
  severity: major
  category: observability
- id: sre-b7fdfd60
  target: '### Task 4: User Preferences & Quiet Hours'
  claim: 'The fallback chain turns an FCM outage into SMS demand: five consecutive FCM failures open the breaker and every push for the next 60 seconds becomes an SMS candidate. At the plan''s own 10,000/s
    target that is 600,000 fallback candidates per breaker-open window. Either the Twilio 1/sec-per-number limit holds and security alerts queue behind a 1/sec drain for hours, or the fleet has enough sending
    numbers and the bill is open-ended. The mitigation names no daily SMS cap, no per-user SMS cap, and no kill switch.'
  evidence: 'Channel preference fallback chain: push → email → SMS

    '
  ask: Multiply 600,000 by your Twilio per-segment rate and tell me whether that is a bill you would approve at 3am. Then add a hard daily SMS spend cap enforced in the service (trip to email, never to
    SMS), make SMS fallback opt-in per notification class, and emit delivery_total with a fallback_from=fcm label so the on-call can tell an FCM outage from real SMS demand in one query.
  severity: major
  category: blast-radius
- id: sre-e2c4b54e
  target: '## Security'
  claim: Fetching credentials once at startup contradicts the risk table's claim that Vault rotation is handled automatically. Rotating the Twilio auth token makes every SMS return 401 until pods restart;
    five 401s open the breaker, the half-open probe 60 seconds later fails again, and SMS stays at 0% until a human restarts the fleet. That restart is the runbook, and nobody has written it. Separately,
    a pod that cannot reach Vault at boot cannot start, so a deploy or HPA scale-out during a Vault incident takes the service toward zero ready pods.
  evidence: 'All credentials fetched from Vault at startup (AppRole auth)

    '
  ask: Renew the Vault lease and hot-swap the channel client on rotation; treat a 401 from a provider as 'refetch credential' rather than a breaker increment; and state what a pod does when Vault is unreachable
    at boot (start on last-known creds from a sealed local cache, or crashloop) and how long the fleet survives that.
  severity: major
  category: credential-rotation
- id: sre-8060685d
  target: '## Architecture'
  claim: 'Redis carries dedup, channel rate limits, the template cache, and the preferences cache, and the plan never says whether the consumer fails open or closed when Redis is unreachable. Fail open:
    no dedup (the zero-duplicate criterion is gone), no SES rate limit so SES throttles at 14/sec, the SES breaker opens, and the fallback chain pushes the load into SMS. Fail closed: every consumer blocks,
    lag grows, and the ''auto-scaling is configured'' mitigation scales pods that all block on the same dead Redis.'
  evidence: 'Redis (dedup + rate limit)

    '
  ask: 'Write the Redis-down behaviour per use: dedup fails closed, rate limiting falls back to a local token bucket at the provider ceiling, preferences fall back to defaults with quiet hours honoured.
    Give the restart window in seconds for a Redis failover and the alert and rotation that owns it on this code path.'
  severity: major
  category: blast-radius
- id: sre-e77ad1dc
  target: '## Risks & Mitigations'
  claim: Consumer parallelism is capped by the topic's partition count, which the plan never states; autoscaling consumers past that number adds idle pods and changes nothing about lag. Keying on user_id
    also means one tenant's billing batch lands on one partition and sits at the head of the line for every other user on it. The mitigation is a sentence in quotes, not a scaling model.
  evidence: 'Kafka consumer lag causes delayed notifications | "Auto-scaling is configured"

    '
  ask: State the partition count sized for 10,000/s, the per-partition throughput you measured to get there, the HPA metric (consumer lag in seconds, not CPU), and the lag threshold that pages. Name the
    rotation.
  severity: major
  category: capacity
- id: sre-26320076
  target: '## Success Criteria'
  claim: A 99.95% success rate across all channels counts recipient hard bounces and dead phone numbers as our failures; on any real user list those alone exceed 0.05% and burn the whole error budget on
    day one, so the SLO alert is permanently red and gets muted. The p99 email latency target is unmeasurable as written because quiet hours hold messages for hours by design.
  evidence: '99.95% delivery success rate across all channels

    '
  ask: Define success as 'accepted by the provider' and track bounces as a separate metric; measure latency from quiet-hours release, not from Kafka ingest; and pick the burn-rate windows (e.g. 1h and 6h)
    that actually page.
  severity: major
  category: slo-definition
- id: sre-6dd687e3
  target: '## Timeline'
  claim: There is no deployment strategy or rollback plan anywhere in the document. With manual offset commit, a rolling deploy or a rollback triggers a consumer rebalance and every uncommitted in-flight
    batch is redelivered, which under a before-send SET NX means dropped alerts and under an after-send SET NX means duplicates. The Week 4 cutover to two active-active regions has no described way to turn
    the second region off if MirrorMaker or logical replication misbehaves, and load testing comes a week after the topology doubles.
  evidence: 'Week 4: Task 6 (multi-region)

    '
  ask: Describe the rollout (rolling with cooperative-sticky assignment, how many consumers rebalance at once), the single command that rolls back a bad release, what happens to messages between provider
    send and offset commit during that rollback, and the switch that pauses region two. Move load testing ahead of Week 4 so the number you are doubling is a measured one.
  severity: major
  category: rollback
dropped_findings: []
---

## Summary

The three wake-ups this plan creates are all sitting in its own numbers. The exactly-once success criterion cannot be met by an architecture with async cross-region Redis and providers that have no idempotency key, so the first page is against a contract the service never had a way to keep. The DLQ alert fires at 100ms of traffic on a bad template push and stays silent on a slow trickle of stuck security alerts, with no replay runbook that accounts for the dedup key. And the push-to-email-to-SMS fallback chain converts every FCM breaker-open into 600,000 SMS candidates per minute at the stated throughput, with a mitigation that names no cap and no kill switch.

Behind those sit a startup-only Vault fetch that turns a routine credential rotation into a full-fleet restart, a Redis that is load-bearing for four things with no stated fail-open or fail-closed behaviour, an autoscaling story that ignores partition count, and an SLO that counts other people's bounced email as our outage. Nothing in the document names a pager rotation, a runbook, a deploy strategy, or a rollback command, and the multi-region topology ships a week before anyone measures the single-region one.
