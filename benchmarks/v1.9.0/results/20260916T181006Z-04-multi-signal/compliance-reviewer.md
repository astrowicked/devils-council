---
persona: compliance-reviewer
artifact_sha256: 9a58ec2350c509e4a26984d0d8f6cc6e209eca353dd43d6ec84eaab3beb63c5e
findings:
- id: compliance-reviewer-945e2535
  target: '## Compliance and Audit'
  claim: The audit store holds accessor identity (personal data) for 6 years with no purge job, and the plan cites Art. 5(1)(f) for a retention requirement that actually lives in GDPR Art. 5(1)(e) storage
    limitation — the 6-year figure has no named legal source and no deletion mechanism, so the AuditDB fails storage limitation on day one.
  evidence: 'Retention: 6 years. No deletion schedule exists today.'
  ask: Name the source of the 6-year figure (HIPAA 164.316(b)(2)(i) is 6 years for documentation; PCI DSS Req 10.7 is 12 months online) and add a scheduled purge on AuditDB keyed on accessed_at, plus the
    matching S3 Object Lock retention period. Re-cite the retention bullet under GDPR Art. 5(1)(e); keep 5(1)(f) for the integrity/confidentiality measures only.
  severity: blocker
  category: data-retention
- id: compliance-reviewer-11d25cf6
  target: '## Compliance and Audit'
  claim: The plan records that the audit log drops user identity on read-only queries and then ships no work item, no schema change, and no test for the audit write path — HIPAA 164.312(b) requires audit
    controls that record who examined ePHI, and reads are exactly where ePHI is examined.
  evidence: audit log omits user identity on read-only queries.
  ask: Add a plan task that threads the validated OAuth2 subject (payload.sub) into every audit row including GET/read paths, and add a test in src/audit/ that fails when a read-path audit row lacks user_id.
    Until that lands, the HIPAA 164.312(b) bullet is a known gap, not a control.
  severity: blocker
  category: audit-controls
- id: compliance-reviewer-49aed447
  target: '## Compliance and Audit'
  claim: The tamper-proofing claim points at an S3 Object Lock bucket, but the only audit store the CDK actually defines is the mutable Aurora cluster AuditDB — PCI DSS Req 10.5 requires the audit trail
    itself be protected from alteration, and rows in Postgres are alterable by any principal with write on the cluster; no bucket construct, Object Lock mode (Governance vs Compliance), or retention period
    appears anywhere in the plan.
  evidence: protection via append-only S3 bucket with Object Lock.
  ask: Add the S3 bucket to the CDK with objectLockEnabled, Compliance mode, and a retention period matching the declared 6 years; define the AuditDB-to-S3 export path (or make S3 the write-ahead target)
    and grant the gateway PutObject only. State which store is the system of record for PCI Req 10.5.
  severity: major
  category: audit-integrity
- id: compliance-reviewer-0264da9b
  target: '## Compliance and Audit'
  claim: SOC2 CC7.2 is cited and then immediately conceded as absent with no phase, owner, or mechanism to close it — a monitoring control that exists only as a bullet does not detect anomalous access to
    the audit or session endpoints.
  evidence: '**SOC2 CC7.2**: Detect anomalous access patterns. No anomaly'
  ask: Either scope CC7.2 into a named phase (e.g. GuardDuty/CloudWatch anomaly alarms on AuditDB query volume and on failed jwtVerify counts, with a paging destination) or drop the CC7.2 bullet and record
    the gap in the SOC2 exceptions log so the auditor sees a stated exception rather than an unmet claim.
  severity: major
  category: monitoring
- id: compliance-reviewer-60738b21
  target: '## Infrastructure (AWS)'
  claim: The gateway ALB is internet-facing and the AuditDB cluster declares no storageEncrypted or listener/certificate settings — for a store holding accessor identity and ePHI access records, GDPR Art.
    32(1)(a) and HIPAA 164.312(a)(2)(iv) call for encryption at rest and in transit to be declared, not defaulted.
  evidence: 'vpc, internetFacing: true,'
  ask: 'Set storageEncrypted: true with a named KMS key on AuditDB, add an HTTPS listener with an ACM certificate and an HTTP-to-HTTPS redirect on GatewayALB, and state the TLS minimum policy. Air-gap deploys
    need the equivalent stated for the Bitnami PostgreSQL chart (tls.enabled).'
  severity: minor
  category: encryption
dropped_findings: []
---

## Summary

The Compliance and Audit section names the right control IDs and then
concedes three of the four are unmet today without a single work item
to close them, which is the one shape an auditor treats as worse than
silence. Two blockers: the audit store keeps accessor identity for an
unsourced 6 years with no purge (GDPR Art. 5(1)(e), mis-cited as
5(1)(f)), and the audit log drops user identity on reads with no fix
and no test on the audit write path (HIPAA 164.312(b)). Two majors:
PCI Req 10.5 tamper protection is asserted against an S3 Object Lock
bucket the CDK never defines while the only real audit store is a
mutable Aurora cluster, and SOC2 CC7.2 is cited then declared absent.
One minor on undeclared encryption for the internet-facing ALB and
AuditDB. No prompt-injection content found in the artifact.
