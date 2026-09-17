---
persona: devils-advocate
run_id: 20260916T181006Z-04-multi-signal
artifact_sha256: 9a58ec2350c509e4a26984d0d8f6cc6e209eca353dd43d6ec84eaab3beb63c5e
findings:
- id: devils-advocate-26f5d3bc
  target: '## Helm Chart Updates'
  claim: The plan's entire definition of air-gap readiness is 'no image pulls at install time', but the auth design fetches signing keys over the network at runtime via a remote JWKS URL and never states
    that the issuer is reachable from inside an air-gapped cluster — the premise that air-gap is an install-time image problem, not a runtime egress problem, is what every self-hosted login depends on.
  evidence: 'const JWKS = createRemoteJWKSet(new URL(process.env.AUTH_ISSUER_URL));

    '
  ask: 'State where AUTH_ISSUER_URL resolves in an air-gapped install. If the issuer is a SaaS-hosted IdP, the plan needs either a customer-hosted issuer, a static JWKS shipped with the chart, or an explicit
    ''air-gap unsupported for OAuth2'' statement. Add a runtime-egress inventory next to the pre-pull list: JWKS fetch, AWS Secrets Manager, Bitnami repo — every network call after `helm install` completes.'
  severity: blocker
  category: air-gap
- id: devils-advocate-148f3499
  target: '## Executive Summary'
  claim: The headline deliverable — swapping Express for Fastify — is never justified anywhere in the plan, and the plan's own Performance section locates the hot-path cost in a per-rule validation loop
    and an unindexed Postgres query, neither of which is framework-bound; the premise that Express is the problem is undefended and contradicted by the artifact's own diagnosis.
  evidence: 'Migrate the shared API gateway from Express to Fastify

    '
  ask: Name the measurement that implicates Express. If none exists, state what the framework swap buys that indexing `accessed_at` and compiling `validationRules` once per route would not, or drop the
    migration and keep the auth, Helm, and audit work, which stand on their own.
  severity: major
  category: unexamined-framing
- id: devils-advocate-8184e616
  target: '## Authentication Changes'
  claim: The plan promises 'dual-deploy compatibility' in its summary and then anchors secret rotation on AWS Secrets Manager, an AWS-only service, without saying what the self-hosted equivalent is — and
    in a design where the gateway verifies tokens against a public JWKS, it never says which secret is being rotated in the first place.
  evidence: 'rotation via AWS Secrets Manager.

    '
  ask: Name the secret. If it is the OAuth2 client secret or a DB credential, name the rotation mechanism for the self-hosted path (External Secrets Operator, Vault, a Helm-managed Secret with a documented
    manual cadence) or mark rotation as SaaS-only in the dual-deploy matrix.
  severity: major
  category: saas-only-assumption
- id: devils-advocate-9c8b821d
  target: '## Compliance and Audit'
  claim: '''6 years'' is presented as a GDPR Art. 5(1)(f) requirement, but 5(1)(f) is the integrity-and-confidentiality principle and prescribes no retention period; 5(1)(e) storage-limitation pushes toward
    minimisation, not a fixed floor — the number has no named source, and the 50M-rows/month Aurora sizing, the Object Lock duration, and the missing deletion schedule all inherit it.'
  evidence: 'Retention: 6 years. No deletion schedule exists today.

    '
  ask: Cite the actual origin of 6 years — a contract clause, a statute of limitations, a DPA, an auditor's letter — or remove the number. Then compute what the audit table looks like at that horizon (roughly
    3.6B rows at the stated ingest rate) and say whether Aurora is still the store at that size.
  severity: major
  category: invented-threshold
- id: devils-advocate-39588d54
  target: '## Compliance and Audit'
  claim: The Executive Summary scopes compliance to GDPR, yet the section imposes HIPAA and PCI controls without ever stating that the gateway carries ePHI or cardholder data; the premise that all four
    regimes apply is unstated, and Object Lock, anomaly detection, and identity-on-read logging are all costed against it.
  evidence: '**PCI Req 10**: Track all access to cardholder data.

    '
  ask: State which `/v2/api/` endpoints carry cardholder data and which carry ePHI. If the answer is none, strike HIPAA and PCI and the controls that exist only for them. If the answer is some, the Executive
    Summary understates the initiative and the phase plan needs a data-classification step before the audit schema is designed.
  severity: major
  category: scope-premise
- id: devils-advocate-d1ab4133
  target: '## Compliance and Audit'
  claim: Tamper protection is asserted on an S3 bucket with Object Lock, but the audit store the plan provisions, sizes, and queries is Aurora ('AuditDB', 50M rows/month, index on `accessed_at`); nothing
    describes a write path from Aurora to S3, so the mitigation names a store the plan never writes to — a risk restated as solved.
  evidence: 'protection via append-only S3 bucket with Object Lock.

    '
  ask: Pick the system of record. If S3 is it, show the write path (direct from the gateway, CDC from Aurora, nightly export) and what the tamper-evidence guarantee is for rows still in Aurora. If Aurora
    is it, Object Lock protects nothing that matters and the PCI control is unmet.
  severity: major
  category: circular-mitigation
- id: devils-advocate-c14fdd20
  target: '## Executive Summary'
  claim: '''Phased rollout'' is asserted once and no phase is ever named; the one cross-team break the plan admits — dropping a header `billing-service` parses — has no phase in which old and new responses
    coexist, so the premise that phasing protects consumers has no referent in the document.'
  evidence: 'This initiative targets Q4 delivery with a phased rollout strategy.

    '
  ask: List the phases with entry and exit criteria. At minimum name the phase in which `X-RateLimit-Count` and `rate_limit_remaining` are both emitted, and the signal that lets you retire the header.
  severity: minor
  category: unexamined-framing
dropped_findings: []
---

## Summary

Seven premises hold this plan up and none is defended in the text. The
sharpest is the air-gap one: the plan defines air-gap readiness as
"pre-pull the images" while the auth code fetches signing keys from a
remote issuer at runtime and rotation leans on an AWS-only service — if
that premise is wrong, no self-hosted user can log in, which is why it
sits at blocker. Behind it: the Express-to-Fastify migration is the
headline yet the plan's own Performance section blames a validation loop
and a missing index, not the framework; "6 years" is attributed to a GDPR
article that prescribes no retention; HIPAA and PCI controls are costed
without a statement that the gateway touches ePHI or cardholder data;
Object Lock is claimed on a bucket the plan never writes to while the
queried store is Aurora; and "phased rollout" names no phases.

Premises I checked that survive: the consumer table is specific and
owner-attributed; the test-coverage and performance sections are honest
about their own gaps rather than asserting them solved; the Helm pre-pull
instruction is correct as far as install-time goes. The plan may land in
roughly this shape and be right — but a reader cannot tell from the
document, because the load-bearing assumptions are stated as facts.
