---
persona: air-gap-reviewer
run_id: 20260916T174434Z-01-over-engineering
artifact_sha256: 2c666cf6eaf5385756910c3c9819dda3412c919d7af2b8d4b387ee51e1e8ac98
findings:
- id: air-gap-reviewer-5494efdb
  target: INPUT.md:9
  claim: Every delivery channel terminates at a public-internet endpoint (api.twilio.com, fcm.googleapis.com, hooks.slack.com, the regional SES API), so in a single-tenant customer cluster behind a deny-all
    egress firewall the fallback chain push → email → SMS exhausts three blocked endpoints in order, each channel's circuit breaker opens after 5 failures and never closes, and a password-change alert is
    silently undeliverable while the success criterion still reads 99.95%.
  evidence: 'Build a microservice that receives notification events via Kafka, renders templates, and delivers via email (SES), SMS (Twilio), push (FCM), and Slack webhook.

    '
  ask: 'Add a self-hosted channel set the plan names explicitly: SMTP relay (customer-supplied host, STARTTLS) as an email provider behind the same interface SES implements, an in-cluster generic webhook
    sink in place of hooks.slack.com, and FCM/Twilio absent. Select channels on a deployment-mode flag at config load (`DEPLOY_MODE=self-hosted` refuses to construct the FCM and Twilio clients) rather than
    discovering the block at first failure, and lazy-init the firebase-admin client so a DROPped SYN to oauth2.googleapis.com cannot hold the consumer''s startup path for the full TCP retry window.'
  severity: blocker
  category: air-gap
- id: air-gap-reviewer-53a40ea0
  target: INPUT.md:62
  claim: The only alert on DLQ depth is a POST to events.pagerduty.com; behind the customer's egress firewall that POST is dropped, so the DLQ that fills fastest in an air-gapped cluster (every channel
    blocked, every message dead-lettered after 3 retries) is also the one nobody gets paged for.
  evidence: '- PagerDuty integration for DLQ depth > 1000

    '
  ask: Express `dlq_depth > 1000` as a PrometheusRule evaluated by the customer-side Alertmanager, and make PagerDuty one Alertmanager receiver behind a Helm value (`alerting.pagerduty.enabled`, default
    `false` in the self-hosted chart). The customer wires their own receiver; the service never opens an outbound socket to PagerDuty itself.
  severity: major
  category: phone-home
- id: air-gap-reviewer-3bede388
  target: INPUT.md:33-34
  claim: Template fetch and cache invalidation both terminate at AWS (a GetObject against s3.<region>.amazonaws.com and an S3 event notification for invalidation), so a customer running MinIO or no object
    store at all gets a render path that fails on the first template load and a compilation cache that can never invalidate, with no endpoint override and no in-image template source named anywhere in the
    plan.
  evidence: '- Handlebars templates stored in S3 with versioning

    - Template compilation cache in Redis (invalidated on S3 event notification)

    '
  ask: Name `TEMPLATE_STORE_ENDPOINT` (S3-compatible, path-style addressing) as the fetch target, ship the release's templates inside the image as the default source when that endpoint is unset, and replace
    event-notification invalidation with a versioned manifest poll (`templates/manifest.json` ETag every 60s) that behaves identically against AWS S3, MinIO, and Ceph RGW.
  severity: major
  category: egress
- id: air-gap-reviewer-1332bec9
  target: INPUT.md:36
  claim: The plan pulls at least four third-party runtime libraries (Handlebars, a Liquid parser, a Markdown-to-HTML converter, the OpenTelemetry SDK) and names no image reference, no registry, and no lockfile,
    so the first self-hosted build resolves them from registry.npmjs.org, which does not resolve behind the customer's firewall.
  evidence: '- Liquid fallback parser for legacy templates

    '
  ask: Commit a lockfile with integrity hashes, build one image in our CI, publish it by digest, and expose an `image.registry` Helm value the customer points at their mirror. List the image digest and
    every direct dependency version in the release manifest so the customer can pre-seed the mirror before the install starts.
  severity: minor
  category: unpinned-dependency
dropped_findings: []
---

## Summary

This plan has no deployment mode in which a machine without public-internet
egress delivers a single notification. The blocker is the channel set itself:
SES, Twilio, FCM, and a Slack webhook are four outbound sockets to four hosts
a self-hosted customer's egress firewall denies by default, and the
preference fallback chain walks through three of them before giving up. The
compounding failure is that the one alarm which would tell anyone the DLQ is
filling is itself a phone-home to PagerDuty. Template storage and cache
invalidation are bound to AWS S3 semantics with no endpoint override, and
the plan names no image digest, registry mirror, or lockfile for the customer
to pre-seed. Each finding above carries a concrete remediation that adds a
config flag or an interface, not a rewrite.

Out of this persona's lane and left for the dual-deploy reviewer: Task 6's
Route53 latency-based routing and cross-region MirrorMaker/Redis Enterprise
replication are SaaS-only topology, and the plan has no single-site variant
that omits them. I did not verify whether the Redis Enterprise license
activation path requires outbound network; the plan does not say, and that
question belongs in the answer.
