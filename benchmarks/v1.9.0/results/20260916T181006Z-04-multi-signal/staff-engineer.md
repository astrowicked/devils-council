---
persona: staff-engineer
run_id: 20260916T181006Z-04-multi-signal
artifact_sha256: 9a58ec2350c509e4a26984d0d8f6cc6e209eca353dd43d6ec84eaab3beb63c5e
findings:
- id: staff-engineer-9bc61e67
  target: '## Shared API Contract'
  claim: The plan removes a header a named consumer parses today and adds a second rate-limit surface in the body at the same time; billing-service breaks on deploy and the gateway now carries two ways
    to say one number.
  evidence: 'The migration drops the `X-RateLimit-Count` header that

    '
  ask: Keep emitting `X-RateLimit-Count` and do not add `rate_limit_remaining`; if the body field must exist, the header stays until billing-service's owner confirms they read the field instead, and only
    then does the deletion land.
  severity: blocker
  category: contract-break
- id: staff-engineer-e358b834
  target: '## Executive Summary'
  claim: The Express-to-Fastify swap is the one deliverable with no stated motivation, no consumer asking for it, and no measured problem it fixes, yet it is what puts 14 files under change during an auth
    rewrite and a compliance push.
  evidence: 'Migrate the shared API gateway from Express to Fastify, consolidate

    '
  ask: Name the Express defect or number that Fastify fixes. If there is none, delete the framework migration from this plan and ship auth + audit on the Express gateway you already run.
  severity: major
  category: yagni
- id: staff-engineer-0a757bf1
  target: '## Infrastructure (AWS)'
  claim: 'One audit log gets three stores: an Aurora cluster in CDK, a Bitnami PostgreSQL subchart in Helm, and an Object-Lock S3 bucket for PCI; the plan never says which one is the record and which two
    are copies.'
  evidence: 'const db = new rds.DatabaseCluster(this, ''AuditDB'', {

    '
  ask: Pick one durable store for audit events (Object-Lock S3 already satisfies the tamper requirement) and delete the other two; if a query surface is needed, derive it from that store rather than double-writing.
  severity: major
  category: complexity
- id: staff-engineer-a6e85265
  target: '## Compliance and Audit'
  claim: The summary scopes this to GDPR audit logging; the compliance section then commits the gateway to HIPAA, PCI, and a SOC2 anomaly-detection capability that does not exist, without establishing that
    this gateway ever touches ePHI or cardholder data.
  evidence: '- **SOC2 CC7.2**: Detect anomalous access patterns. No anomaly

    '
  ask: Cut the compliance section to the regime the summary names. Anomaly detection is its own project with its own owner; a data-classification statement (does /v2/api carry PHI or PAN at all?) decides
    whether HIPAA and PCI belong here.
  severity: major
  category: scope
- id: staff-engineer-27944138
  target: '## Authentication Changes'
  claim: The gateway verifies tokens against a remote JWKS, so it holds no signing secret; the 24-hour Secrets Manager rotation names nothing in the plan that actually rotates.
  evidence: 'The secret rotation moves from 90-day manual to 24-hour automated

    '
  ask: Name the secret. If it is the DB password, say so and move the sentence to the infrastructure section; if nothing remains after JWKS, delete the rotation work.
  severity: minor
  category: complexity
- id: staff-engineer-7be51a31
  target: '## Authentication Changes'
  claim: '`createHash` is imported and never used; the snippet is a resource-server JWT check, and PKCE (the stated flow) happens in the client, not here.'
  evidence: 'import { createHash } from ''crypto'';

    '
  ask: Delete the import. Rename the section to what the gateway actually does (bearer-token validation) and leave PKCE to the client that runs the authorization-code exchange.
  severity: nit
  category: dead-code
- id: staff-engineer-0e48497a
  target: '### values.yaml changes'
  claim: Chart 3.0.0 ships image 2.0.0; two independent version lines for one artifact drift from the first release and nobody has defined what a chart major bump means without an image change.
  evidence: 'tag: "2.0.0"

    '
  ask: Pin the chart's appVersion to the image tag and bump them together, or state the one case where they diverge on purpose.
  severity: nit
  category: complexity
dropped_findings: []
---

## Summary

The plan bundles four unrelated deliverables (framework swap, auth rewrite,
Helm major, multi-regime compliance) into one Q4 release, and the one with
the largest blast radius, Express to Fastify, is the only one nobody asked
for. Meanwhile the shared contract quietly breaks billing-service by
dropping a header it parses. The single sharpest cut: drop Fastify, pick one
audit store instead of three, and hold the compliance section to the GDPR
scope the summary already declared. What remains is a plan small enough to
ship.
