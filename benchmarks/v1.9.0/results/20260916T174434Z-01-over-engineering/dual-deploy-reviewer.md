---
persona: dual-deploy-reviewer
run_id: 20260916T174434Z-01-over-engineering
artifact_sha256: 2c666cf6eaf5385756910c3c9819dda3412c919d7af2b8d4b387ee51e1e8ac98
findings:
- id: dual-deploy-reviewer-14f1071c
  target: '## Security'
  claim: Startup hard-depends on a Vault server reachable with an AppRole; a self-hosted KOTS install has no Vault, the plan names no alternative credential source, so the pod cannot come up in single-tenant
    mode.
  evidence: 'All credentials fetched from Vault at startup (AppRole auth)

    '
  ask: 'Define the credential source as a Helm switch with a self-hosted default: `vault.enabled: false` plus `channels.credentialsSecretRef` pointing at a Kubernetes Secret the KOTS config writes. Vault
    is the SaaS path only. If neither is set, fail startup with a readable error naming the two values, not a Vault connection timeout. Also strike the risk-table line `"Vault handles credential rotation
    automatically"` — that mitigation only exists on the SaaS plane.'
  severity: blocker
  category: saas-only-assumption
- id: dual-deploy-reviewer-9341710e
  target: '## Approach'
  claim: Email is the one channel with a success-criteria SLO and its only implementation is SES, which needs an AWS account and IAM credentials; a self-hosted (and any air-gapped) customer has no email
    delivery path at all, and SMS/push via Twilio/FCM are unreachable from an air-gapped cluster.
  evidence: 'delivers via email (SES), SMS (Twilio), push (FCM), and Slack webhook

    '
  ask: 'Add a generic SMTP channel and make it the self-hosted default behind `email.provider: smtp|ses`. For Twilio and FCM, gate each behind `channels.sms.enabled` / `channels.push.enabled` defaulting
    to false in the KOTS values, and do not expose a KOTS config field for a channel the cluster cannot reach — a field that accepts a Twilio SID and then never sends is a guaranteed support ticket.'
  severity: major
  category: dual-deploy
- id: dual-deploy-reviewer-c73b057d
  target: '### Task 2: Template Engine'
  claim: Cache invalidation rides on S3 event notifications, an AWS control-plane feature; on the MinIO or customer object store a KOTS install gets, no event fires, the Redis compile cache never invalidates,
    and a template edit does nothing until someone restarts the pod.
  evidence: 'Template compilation cache in Redis (invalidated on S3 event notification)

    '
  ask: Invalidate on read via object ETag/version comparison with a short TTL, or expose an explicit admin `POST /templates/invalidate`, and treat the S3 event notification as a SaaS-only latency optimisation.
    Name the object-store endpoint as `templates.store.endpoint` with a default that points at the bundled MinIO.
  severity: major
  category: saas-only-assumption
- id: dual-deploy-reviewer-ac67b87e
  target: '## Architecture'
  claim: Kafka is the sole ingress and one of five stateful dependencies (Kafka, PostgreSQL, Redis, S3, Vault) the plan names without deciding bundled-vs-external for the self-hosted install; there is no
    Helm value for a customer-provided broker endpoint and no bundled broker, so a single-tenant install has nothing to consume from.
  evidence: 'Kafka topic (notifications.v1)

    '
  ask: For each dependency, ship a `<dep>.enabled` (bundled, e.g. Strimzi or Redpanda for Kafka) / `<dep>.external.endpoint` pair whose defaults render a working single-node KOTS install with no `--set`.
    Add a `helm template` CI job using the KOTS values file that asserts the render succeeds with zero overrides.
  severity: major
  category: dual-deploy
- id: dual-deploy-reviewer-4c4abced
  target: '### Task 6: Multi-Region Active-Active Deployment'
  claim: Task 6 is SaaS-only by construction — Route53, MirrorMaker 2, and Redis Enterprise cross-region replication have no meaning in a one-cluster single-tenant install — yet the plan never labels it
    as such, so every region/replication value it introduces becomes a KOTS field the self-hosted build must silently ignore.
  evidence: 'Route53 latency-based routing for template API

    '
  ask: 'Label Task 6 `saas-only` in the plan. Put all of its values under `multiRegion.enabled: false` by default, keep them out of the KOTS config schema entirely, and add a render test with the KOTS values
    that asserts no MirrorMaker, Route53, or Redis Enterprise resources appear.'
  severity: major
  category: saas-only-assumption
- id: dual-deploy-reviewer-28ae3be4
  target: '### Task 1: Kafka Consumer with Exactly-Once Processing'
  claim: There is no tenant or org identifier anywhere in this plan; in the multi-tenant SaaS cluster one Redis and one `notifications.v1` topic serve every tenant, so an `event_id` that is only unique
    within a tenant collides across tenants and the second tenant's notification is silently dropped as a duplicate.
  evidence: 'Deduplication via Redis SET NX with 24h TTL on event_id

    '
  ask: Key the dedup entry on `{tenant_id}:{event_id}` (or mandate a globally unique UUIDv7 `event_id` in the topic schema and enforce it at the producer), and include `tenant_id` alongside `user_id` in
    the partition key. In single-tenant mode `tenant_id` is a constant — that path needs its own test fixture so it is not a no-op nobody runs.
  severity: major
  category: multi-tenant-isolation
- id: dual-deploy-reviewer-53231dae
  target: '### Task 5: Observability Stack'
  claim: The DLQ alert routes to our PagerDuty and the dashboards live in our Grafana; a self-hosted customer's DLQ backs up past 1000 and either pages us about a cluster we cannot reach or pages nobody.
  evidence: 'PagerDuty integration for DLQ depth > 1000

    '
  ask: Ship the DLQ threshold as a PrometheusRule in the chart so it fires in the customer's own Alertmanager; wire the PagerDuty receiver only when `alerting.pagerduty.routingKey` is set (unset in the
    KOTS values). Ship the Grafana dashboards as ConfigMaps with the sidecar label so the customer's Grafana picks them up.
  severity: minor
  category: dual-deploy
dropped_findings: []
---

## Summary

This plan is written as if there is exactly one deployment target and it is our AWS account: SES for email, S3 event notifications for cache invalidation, Vault AppRole at startup, Route53 and Redis Enterprise for Task 6, our PagerDuty for the DLQ alert. Not one line says "self-hosted", "KOTS", or "bundled", and not one dependency has a customer-provided-endpoint value named. The Vault-at-startup line is the one that stops the pod from booting in a single-tenant install, so it carries the blocker; SES-only email and the never-invalidating template cache are the two that produce the "I changed the setting and nothing happened" ticket.

The SaaS side has its own break: there is no `tenant_id` anywhere, so the Redis dedup key and the Kafka partition key are single-tenant designs running in a multi-tenant cluster. I did not delegate to Codex — there is no chart here to scan, only prose, and every finding above is anchored to a line in that prose.
