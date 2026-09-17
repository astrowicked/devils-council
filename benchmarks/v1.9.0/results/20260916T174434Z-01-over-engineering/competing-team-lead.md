---
persona: competing-team-lead
artifact_sha256: 2c666cf6eaf5385756910c3c9819dda3412c919d7af2b8d4b387ee51e1e8ac98
findings:
- id: competing-team-lead-fd05e61e
  target: '## Architecture'
  claim: Creating the `notifications.v1` topic turns every API server handler that sends a notification inline today into a Kafka producer bound to an unpublished event schema -- the password-change handler,
    the billing-update handler, and the security-alert handler each have to emit `event_id` (Task 1 dedup), `user_id` (Task 1 partition key), a locale (Task 2 i18n), and a security-critical flag (Task 4
    DND override) for this service to work, and not one of those fields, call sites, or owning teams appears in the plan or the five-week timeline.
  evidence: Currently notifications are sent inline during API request handling
  ask: Publish the `notifications.v1` event schema (registry-backed; `event_id`, `user_id`, `locale`, `security_critical` marked required) before Task 1 starts, and add a cutover table listing each inline
    send site by handler and owning team with the week it switches to producing.
  severity: blocker
  category: contract-addition
- id: competing-team-lead-19918361
  target: '### Task 1: Kafka Consumer with Exactly-Once Processing'
  claim: Dedup on `event_id` only yields zero duplicates if the producer reuses the same `event_id` across its own publish retries -- an API handler that mints a fresh id on retry (the default for a fire-and-forget
    client) walks straight past `SET NX`, so the billing-update path sends two billing emails and the exactly-once success criterion now rests on a producer contract nobody has written down.
  evidence: '- Deduplication via Redis SET NX with 24h TTL on event_id'
  ask: Define `event_id` in the producer contract as deterministic per business event (source record id plus event type), state that retries must reuse it, and add a duplicate-injection test that publishes
    the same billing event twice from a producer and asserts one delivery.
  severity: major
  category: contract-semantics
- id: competing-team-lead-e43a801d
  target: '### Task 6: Multi-Region Active-Active Deployment'
  claim: Active-active consumers on a MirrorMaker-replicated topic both see every event, and the dedup key lives in a Redis that replicates asynchronously between regions -- the two consumers race `SET
    NX`, both win, and every producer promised zero duplicates gets two deliveries; the Twilio sending number is also shared by both regions, so two independent 1/sec limiters push 2/sec at one number and
    Twilio 429s the security-alert SMS path.
  evidence: '- Kafka MirrorMaker 2 for cross-region replication'
  ask: Pin each user_id partition to exactly one consuming region (single-writer per partition, the other region failover-only) or make the dedup store a single synchronous authority; enforce the Twilio
    per-number limit in one place rather than once per region; move Task 6 behind a load test that proves single-region exactly-once first.
  severity: major
  category: region-duplication
- id: competing-team-lead-e100f7a8
  target: '### Task 4: User Preferences & Quiet Hours'
  claim: Preferences live in this service's PostgreSQL but nothing in the plan writes them -- the account settings surface on the API servers is where a user sets quiet hours and channel choice, and the
    plan leaves it either writing directly into tables owned by the notification service (schema coupling to a database it does not own) or with nowhere to write at all.
  evidence: '- Preferences stored in PostgreSQL with 5-minute TTL Redis cache'
  ask: Add a preferences read/write endpoint with its request shape, name the account settings surface as its caller, and state whether an existing preference store on the API servers migrates into this
    service or is proxied.
  severity: major
  category: missing-write-path
- id: competing-team-lead-57172381
  target: '### Task 2: Template Engine'
  claim: The plan ships a template preview API and fronts a template API with Route53 latency routing without naming a single caller or saying who may write templates into the versioned S3 bucket -- whoever
    gets bucket write fires the S3 event, drops the Redis compile cache, and cascade-invalidates the dependency graph in production, with no promotion step between an edit and the next password-reset email.
  evidence: '- Template preview API with mock data injection'
  ask: Name the template authors and the preview API client, gate S3 template writes behind a staging-prefix-then-prod-prefix promotion instead of live invalidation, and drop Route53 routing for an API
    with no external caller on the list.
  severity: major
  category: unnamed-caller
dropped_findings: []
---

## Summary

This plan moves notification sending out of the API servers and onto a Kafka topic, which means the API server handlers for password changes, billing updates, and security alerts all become producers of a contract that is never written down. Task 1 needs `event_id` and `user_id` from them, Task 2 needs a locale, Task 4 needs a security-critical flag, and the timeline has no week in which any of those handlers change. That is the blocker: the service is built to a schema its only producers have never seen, and the exactly-once promise depends on producer retry behaviour the plan does not specify.

The remaining findings are shared surfaces introduced without a named party on the other side. A preferences store with no write path leaves the account settings surface either coupling to this service's tables or unable to save quiet hours. A template API and an S3 template bucket with unnamed authors put live invalidation of password-reset emails in the hands of whoever gets bucket write. And the active-active region design defeats its own dedup: both regions consume every mirrored event, the Redis authority replicates asynchronously, and the shared Twilio number gets rate-limited from two places at once. The Vault-at-startup versus rotation contradiction is real too, but I leave that to the SRE lane; my ask is that every one of these surfaces gets a named producer or caller before the five weeks start.
