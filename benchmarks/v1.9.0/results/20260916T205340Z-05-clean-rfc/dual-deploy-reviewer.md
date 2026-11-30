---
persona: dual-deploy-reviewer
artifact_sha256: a04ccbc9d48104540af51632083951f17719b8cc8bddb2eea1ce4f08e1e7566e
findings:
- target: INPUT.md:8
  claim: 'The winning option is justified by a Redis cluster that exists only in the SaaS control plane. A KOTS single-tenant install has no pre-existing Redis; the RFC names neither a bundled Redis StatefulSet
    (`redis.enabled: true` default for self-hosted) nor a KOTS config field for an external endpoint (`redis.external.url`). As written the worker has nowhere to connect on a self-hosted install and the
    only failure signal is a connect-refused loop at pod start.'
  evidence: '1. Redis + BullMQ — simple, runs in our existing Redis cluster.

    '
  ask: Add a `Deployment modes` section that names the Helm value the chart reads for the BullMQ connection, states its self-hosted default (bundled Redis in the release namespace) and states which value
    the SaaS overlay sets to point at the shared cluster. If the team is not prepared to ship and support a bundled Redis for customers, that cost belongs in the option comparison, not in a footnote after
    selection.
  severity: blocker
  category: dual-deploy
  id: dual-deploy-reviewer-a26d6efd
- target: INPUT.md:13
  claim: '`Reuses existing infra` is the deciding argument and it is only true for one of the two deployment targets. In the customer''s KOTS cluster there is no existing infra to reuse; the self-hosted
    cost of this decision is a new stateful component the customer must back up, size, and upgrade. That cost is zero in the RFC because the RFC was written from the SaaS seat.'
  evidence: 'Go with Redis + BullMQ. Reuses existing infra. Team already knows the stack.

    '
  ask: 'Restate the proposal with a second sentence for self-hosted: which Redis image, which chart, who owns its upgrade path in the KOTS release, and what the KOTS support bundle collects from it. If
    the answer is `the customer brings their own Redis`, name the KOTS config field and its validation regex.'
  severity: major
  category: saas-only-assumption
  id: dual-deploy-reviewer-7fd6673c
- target: INPUT.md:7-10
  claim: The option list has no deployment-mode column. Option 3 cannot run in an air-gapped self-hosted install at all, and option 2 is the only one that runs on infra every KOTS install already ships
    (the application Postgres). The RFC rejected the single option with a guaranteed single-tenant fallback without recording that property as a criterion.
  evidence: '2. PostgreSQL `LISTEN/NOTIFY` + a custom worker.

    3. AWS SQS — managed, pay-per-message.

    '
  ask: Add a `Runs in self-hosted KOTS without new infra` row to the comparison and fill it for all three options. If Redis still wins after that row is filled, the decision is defensible; today the row
    is missing and the RFC cannot show it was weighed.
  severity: major
  category: dual-deploy
  id: dual-deploy-reviewer-71302daf
- target: INPUT.md:16
  claim: This open question has two different answers and the RFC asks it once. In SaaS, Redis failure means a managed cluster failover. In self-hosted, a bundled single-replica Redis without `appendonly
    yes` loses every queued email on a pod restart, and a KOTS upgrade restarts pods. No persistence setting, PVC, or replica count is named for the self-hosted Redis.
  evidence: '- What happens if Redis fails? (BullMQ has no cross-Redis replication.)

    '
  ask: Split the question by mode. For self-hosted, name the Redis persistence mode the chart sets (`appendonly yes` plus a PVC) and state whether queued jobs survive a `kubectl rollout restart`. For SaaS,
    name the failover behaviour of the existing cluster and whether BullMQ's blocking connections reconnect across it.
  severity: major
  category: dual-deploy
  id: dual-deploy-reviewer-9bf4caea
- target: INPUT.md:19
  claim: In SaaS the `existing Redis cluster` is one keyspace shared by every tenant, so email bodies for all customers sit in the same Redis with only a BullMQ queue name between them. The RFC names no
    per-tenant queue prefix, no per-tenant Redis logical DB, and no key ACL. In self-hosted this question is moot because the customer owns the Redis; the exposure is SaaS-only and the RFC does not say
    which mode it is asking about.
  evidence: '- Retention / PII: email bodies sit in Redis until processed — acceptable?

    '
  ask: 'Answer the retention question for SaaS specifically: name the tenant isolation mechanism in the shared Redis (queue prefix per tenant at minimum, Redis ACL per worker identity preferably) or move
    the payload out of the job body and pass a reference the worker resolves with tenant-scoped credentials.'
  severity: major
  category: saas-only-assumption
  id: dual-deploy-reviewer-164d3352
- target: INPUT.md:17
  claim: Queue-depth and dead-letter monitoring lands on the SaaS Prometheus for free; the KOTS install has only what the chart ships. No BullMQ exporter, ServiceMonitor, or KOTS support-bundle collector
    is named, so a self-hosted customer whose emails stop sending has no metric to look at and support has nothing to ask them to attach.
  evidence: '- How do we monitor queue depth and dead-lettered jobs?

    '
  ask: Name the exporter the chart ships for self-hosted (bull-exporter sidecar or a `/metrics` endpoint on the worker) and add a KOTS support-bundle collector that dumps `bull:*:failed` counts. State that
    the SaaS deployment scrapes the same endpoint so both modes share one metric name.
  severity: minor
  category: dual-deploy
  id: dual-deploy-reviewer-ef394446
dropped_findings: []
---

## Summary

Every load-bearing sentence in this RFC is true only from the SaaS seat. The proposal wins on `runs in our existing Redis cluster` and `Reuses existing infra`, and neither statement holds inside a customer's KOTS cluster, where there is no Redis until this chart ships one or asks for an endpoint. The RFC names neither a bundled Redis nor a KOTS config field, so a self-hosted install of this design has nowhere to connect at pod start. That is the blocker, and it is not a portability nuance: it is the specific missing Helm value.

The comparison table has no deployment-mode row, which is how the one option that runs on infra every KOTS install already has (the application Postgres) lost to one that needs new stateful infra on the customer side, and how an AWS-only option stayed on the list. Three of the four open questions have different answers per mode and are each asked once: Redis failure is a managed failover in SaaS and lost emails on a pod restart in self-hosted; PII retention is a shared-keyspace tenant-isolation problem in SaaS and moot in self-hosted; monitoring is free in SaaS and absent in self-hosted unless the chart ships an exporter. None of that requires Codex; the artifact has no templates to scan.
