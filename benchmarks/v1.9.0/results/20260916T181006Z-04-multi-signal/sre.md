---
persona: sre
artifact_sha256: 9a58ec2350c509e4a26984d0d8f6cc6e209eca353dd43d6ec84eaab3beb63c5e
findings:
- id: sre-708c03e8
  target: '## Shared API Contract'
  claim: 'The plan ships a known break of billing-service: the header it parses is dropped in the same deploy that adds a required response field, so the first canary pod that takes a /v2/api/usage request
    starts corrupting usage billing, and the page lands on the Billing Team''s rotation for a gateway change they did not deploy.'
  evidence: 'The migration drops the `X-RateLimit-Count` header that

    '
  ask: Emit both `X-RateLimit-Count` and `rate_limit_remaining` for one full release cycle, land billing-service's parser change first, and put the dual-emit removal in a separate PR gated on a zero-reads
    metric for the old header. Name who in Billing gets the page when `/v2/api/usage` parse failures start, and put the gateway rollback command in their runbook, not just ours.
  severity: blocker
  category: contract-break
- id: sre-9e23bbc7
  target: '## Executive Summary'
  claim: 'There is no rollback plan: the plan swaps the HTTP framework, replaces session auth with bearer tokens, and bumps the chart major in one initiative, and never says what happens to a user holding
    an OAuth2 access token when we roll the gateway back to the session-based build at 3am.'
  evidence: 'This initiative targets Q4 delivery with a phased rollout strategy.

    '
  ask: 'Write the rollback section: which of the phases are independently reversible, whether the rolled-back gateway accepts the new tokens or 401s every logged-in user (and for how long — token TTL),
    the exact `helm rollback` target for each phase, and what the AuditDB schema migration does on a downgrade. ''Phased'' names a forward direction only.'
  severity: major
  category: rollback
- id: sre-4591ed55
  target: '## Authentication Changes'
  claim: JWKS is fetched from the issuer at module load with no timeout, no cooldown, and no fallback; a missing AUTH_ISSUER_URL throws inside `new URL()` before the process listens, so a bad env var puts
    all 3 replicas in CrashLoopBackOff at once, and an issuer outage during a rolling restart means new pods can validate zero tokens while old pods are being terminated.
  evidence: 'const JWKS = createRemoteJWKSet(new URL(process.env.AUTH_ISSUER_URL));

    '
  ask: 'Pass `timeoutDuration` and `cooldownDuration` to createRemoteJWKSet, validate the env at startup with a readable error, make the readiness probe fail until the first JWKS fetch succeeds so the rollout
    stalls instead of completing onto pods that reject everything, and state what the air-gapped deployment points AUTH_ISSUER_URL at when the issuer is not reachable from the cluster. Blast radius today:
    100% of authenticated traffic for the duration of the rollout.'
  severity: major
  category: dependency
- id: sre-81849be6
  target: '## Authentication Changes'
  claim: Moving to 24-hour rotation turns a quarterly manual event into 365 unattended rotations a year, each one a chance to invalidate the secret the running pods have cached, and the plan carries no
    overlap window, no re-read strategy, no rotation-failure alert, and no tests for the rotation path.
  evidence: 'rotation via AWS Secrets Manager.

    '
  ask: Specify the two-version overlap (AWSCURRENT + AWSPREVIOUS both accepted), how a pod picks up the new value without a restart, and the alert on the Secrets Manager rotation Lambda failure with the
    rotation that owns it. Then say what self-hosted does, because there is no Secrets Manager in an air-gapped cluster and the Helm section is silent on it.
  severity: major
  category: blast-radius
- id: sre-80fefb28
  target: '## Performance Considerations'
  claim: The audit log write is on every request and the read path already degrades to a sequential scan at the stated volume, but the plan never says whether the gateway fails closed or open when AuditDB
    is slow or down; fail-closed is a full API outage triggered by a database on another team's dashboard, fail-open is a silent HIPAA/PCI gap nobody is paged for.
  evidence: '50M rows/month, performance degrades to sequential scan.

    '
  ask: Pick one and write it down. If the audit write is synchronous, give me the AuditDB p99 write latency budget and the alert that fires before the gateway's own latency SLO burns; if it is async, name
    the buffer, its bound, and the metric for dropped audit records. Add the `accessed_at` index and range partitioning in this plan, not a follow-up; the sequential scan runs against the same writer the
    request path depends on.
  severity: major
  category: blast-radius
- id: sre-9146fd25
  target: '## Compliance and Audit'
  claim: Six-year retention with no deletion schedule at 50M rows/month is 3.6 billion rows in one Aurora table with no partitioning plan, plus an Object Lock bucket that by definition cannot be pruned;
    the storage-full page arrives before the retention question is ever answered.
  evidence: 'categories. Retention: 6 years. No deletion schedule exists today.

    '
  ask: 'State the monthly partition scheme, the tiering job that moves closed partitions to S3, the Aurora storage alarm threshold, and which rotation gets paged when the tiering job fails for 3 consecutive
    nights. Self-hosted gets the Bitnami chart''s single Postgres for the same 6 years: give that customer a PVC sizing number and a backup runbook.'
  severity: major
  category: capacity
- id: sre-d03c05e1
  target: '## Performance Considerations'
  claim: With no request rate and no p99 budget there is no SLO, so there is no alert threshold, so the first signal that the per-request validation loop has grown past the tipping point will be a customer
    ticket, not a page.
  evidence: 'or p99 latency budget. The `validationRules` array grows with each

    '
  ask: Give me the current Express p99 and request rate from the existing ALB metrics as the baseline, set the Fastify p99 target relative to it, and wire a burn-rate alert on it before the first canary.
    Cap `validationRules` per endpoint or document the number at which the loop alone exceeds the budget.
  severity: minor
  category: observability
- id: sre-ce3ed00f
  target: '### values.yaml changes'
  claim: Chart 3.0.0 ships image tag 2.0.0, so `helm rollback` to the previous chart revision may or may not roll the image, and the on-call has to read two version numbers to know what is actually running.
  evidence: 'version: 3.0.0

    '
  ask: Align the chart appVersion and the default image tag, or document the version matrix in the runbook so a 3am `helm history` reads unambiguously.
  severity: nit
  category: rollback
dropped_findings: []
---

## Summary

The pager scenarios here are not hypothetical, they are written into the plan and left unresolved. The billing-service header drop is a contract break we already know about and are shipping anyway, onto another team's rotation. The auth change has three separate ways to take down 100% of authenticated traffic during a normal rollout (bad env var, issuer unreachable at pod start, daily rotation without an overlap window) and no rollback story for the tokens already issued. The audit path is the slow-burn one: a synchronous write to a table that already scans sequentially at the stated volume, with six years of unbounded growth and no fail-open/fail-closed decision, in both Aurora and a chart-deployed Postgres the customer owns.

What I need before this lands is boring: a rollback section per phase, an SLO number with an alert on it, an explicit AuditDB failure mode, and a rotation-overlap design that also answers the air-gapped case. None of it is architecture; all of it is what I read at 3am.
