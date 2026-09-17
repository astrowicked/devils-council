## Contradictions

- **Staff Engineer** (staff-engineer-9bc61e67): «The plan removes a header a named consumer parses today and adds a second rate-limit surface in the body at the same time; billing-service breaks on deploy and the gateway now carries two ways to say one number.»
  **SRE** (sre-708c03e8): «The plan ships a known break of billing-service: the header it parses is dropped in the same deploy that adds a required response field, so the first canary pod that takes a /v2/api/usage request starts corrupting usage billing, and the page lands on the Billing Team's rotation for a gateway change they did not deploy.»
  **Product Manager** (product-manager-8afa4313): «The plan names Billing Team as the owner of the one consumer that parses `X-RateLimit-Count`, then drops that header in the same paragraph with no sign-off, migration window, or ticket from Billing Team — a named stakeholder's existing workflow breaks on deploy and nobody in this document asked them.»
  *Tension:* Same blocker, three remedies. Staff Engineer treats the body field itself as the defect (keep the header, do not add `rate_limit_remaining`); SRE wants dual-emit for a full release cycle gated on a zero-reads metric; Product Manager wants a written Billing Team ack before anything lands. The plan has to pick whether the fix is deletion, coexistence, or sign-off.

- **Staff Engineer** (staff-engineer-0a757bf1): «One audit log gets three stores: an Aurora cluster in CDK, a Bitnami PostgreSQL subchart in Helm, and an Object-Lock S3 bucket for PCI; the plan never says which one is the record and which two are copies.»
  **SRE** (sre-9146fd25): «Six-year retention with no deletion schedule at 50M rows/month is 3.6 billion rows in one Aurora table with no partitioning plan, plus an Object Lock bucket that by definition cannot be pruned; the storage-full page arrives before the retention question is ever answered.»
  **Compliance Reviewer** (compliance-reviewer-49aed447): «The tamper-proofing claim points at an S3 Object Lock bucket, but the only audit store the CDK actually defines is the mutable Aurora cluster AuditDB — PCI DSS Req 10.5 requires the audit trail itself be protected from alteration, and rows in Postgres are alterable by any principal with write on the cluster; no bucket construct, Object Lock mode (Governance vs Compliance), or retention period appears anywhere in the plan.»
  *Tension:* Staff Engineer's ask is subtraction (one durable store, delete the other two); SRE's ask is partitioning plus a tiering job from Aurora to S3; Compliance Reviewer's ask adds the missing bucket construct with an export path. Two of three asks build on the multi-store shape the third wants gone.

- **Devil's Advocate** (devils-advocate-9c8b821d): «'6 years' is presented as a GDPR Art. 5(1)(f) requirement, but 5(1)(f) is the integrity-and-confidentiality principle and prescribes no retention period; 5(1)(e) storage-limitation pushes toward minimisation, not a fixed floor — the number has no named source, and the 50M-rows/month Aurora sizing, the Object Lock duration, and the missing deletion schedule all inherit it.»
  **Compliance Reviewer** (compliance-reviewer-945e2535): «The audit store holds accessor identity (personal data) for 6 years with no purge job, and the plan cites Art. 5(1)(f) for a retention requirement that actually lives in GDPR Art. 5(1)(e) storage limitation — the 6-year figure has no named legal source and no deletion mechanism, so the AuditDB fails storage limitation on day one.»
  *Tension:* Identical diagnosis, opposite remedies. Devil's Advocate would remove the number unless a contract, statute, or auditor letter is produced; Compliance Reviewer offers HIPAA 164.316(b)(2)(i) as a plausible source and asks for a purge plus an Object Lock period that honour the six years. One strikes the threshold, the other operationalises it.

- **Staff Engineer** (staff-engineer-a6e85265): «The summary scopes this to GDPR audit logging; the compliance section then commits the gateway to HIPAA, PCI, and a SOC2 anomaly-detection capability that does not exist, without establishing that this gateway ever touches ePHI or cardholder data.»
  **Devil's Advocate** (devils-advocate-39588d54): «The Executive Summary scopes compliance to GDPR, yet the section imposes HIPAA and PCI controls without ever stating that the gateway carries ePHI or cardholder data; the premise that all four regimes apply is unstated, and Object Lock, anomaly detection, and identity-on-read logging are all costed against it.»
  **Compliance Reviewer** (compliance-reviewer-11d25cf6): «The plan records that the audit log drops user identity on read-only queries and then ships no work item, no schema change, and no test for the audit write path — HIPAA 164.312(b) requires audit controls that record who examined ePHI, and reads are exactly where ePHI is examined.»
  *Tension:* Staff Engineer, Devil's Advocate, and Product Manager (product-manager-2f33f059) want HIPAA and PCI struck until a data-classification step proves the gateway carries ePHI or PAN; Compliance Reviewer's blocker assumes HIPAA applies and demands identity-on-read audit rows now. Whether 164.312(b) is in scope at all is the question the plan never answers, and the two camps have built opposite asks on top of it.

- **Staff Engineer** (staff-engineer-27944138): «The gateway verifies tokens against a remote JWKS, so it holds no signing secret; the 24-hour Secrets Manager rotation names nothing in the plan that actually rotates.»
  **SRE** (sre-81849be6): «Moving to 24-hour rotation turns a quarterly manual event into 365 unattended rotations a year, each one a chance to invalidate the secret the running pods have cached, and the plan carries no overlap window, no re-read strategy, no rotation-failure alert, and no tests for the rotation path.»
  *Tension:* Staff Engineer's ask ends in "delete the rotation work" if no secret survives the JWKS design; SRE's ask is a full two-version overlap design with alerts and a self-hosted equivalent. Delete versus harden, on a secret nobody in the plan has named (Devil's Advocate devils-advocate-8184e616 and Security Reviewer security-reviewer-e960bb70 both make the same "name the secret" point).

## Top-3 Blocking Concerns

1. **SRE** (sre-708c03e8; also staff-engineer-9bc61e67, product-manager-8afa4313): `## Shared API Contract` — the `X-RateLimit-Count` header is dropped in the same deploy that adds a required body field, breaking billing-service on the first canary pod with no coexistence phase. sev=blocker from three personas. Candidate by severity; also the target with the widest persona overlap.
2. **Security Reviewer** (security-reviewer-fd578609): `INPUT.md:21` — `audience: process.env.AUTH_AUDIENCE` hands jose `undefined` when the variable is unset, which disables the `aud` check entirely, so a self-hosted operator who misses one env var accepts any token the issuer ever minted. sev=blocker. Candidate by severity.
3. **Devil's Advocate** (devils-advocate-26f5d3bc): `## Helm Chart Updates` — air-gap readiness is defined as an install-time pre-pull while `createRemoteJWKSet` fetches signing keys from a remote issuer at runtime, so every self-hosted login depends on egress the plan never inventories. sev=blocker. Candidate by severity; SRE (sre-4591ed55) raises the same AUTH_ISSUER_URL reachability question under `## Authentication Changes`.

## Agreements

- **Staff Engineer** (staff-engineer-e358b834), **Product Manager** (product-manager-4ea59697), and **Devil's Advocate** (devils-advocate-148f3499) agree the Express-to-Fastify swap has no stated motivation, no requester, and no measured problem; Devil's Advocate adds that the plan's own Performance section blames a validation loop and a missing index, not the framework. **SRE** (sre-9e23bbc7) agrees from the rollback side: bundling the framework swap with the auth rewrite leaves no reversible phase.
- **Devil's Advocate** (devils-advocate-d1ab4133), **Security Reviewer** (security-reviewer-ee54e711), **Compliance Reviewer** (compliance-reviewer-49aed447), and **Staff Engineer** (staff-engineer-0a757bf1) agree the Object Lock tamper-protection claim names an S3 bucket the plan never writes to while the store actually provisioned, sized, and queried is mutable Aurora.
- **Devil's Advocate** (devils-advocate-9c8b821d), **Compliance Reviewer** (compliance-reviewer-945e2535), **Product Manager** (product-manager-2f33f059), and **SRE** (sre-9146fd25) agree the 6-year retention figure has no named source and is mis-cited to GDPR Art. 5(1)(f); SRE adds that the number drives 3.6B unpartitioned rows.
- **Staff Engineer** (staff-engineer-a6e85265), **Product Manager** (product-manager-2f33f059), and **Devil's Advocate** (devils-advocate-39588d54) agree HIPAA and PCI were added to a GDPR-scoped summary without any statement that the gateway carries ePHI or cardholder data.
- **Staff Engineer** (staff-engineer-27944138), **SRE** (sre-81849be6), **Devil's Advocate** (devils-advocate-8184e616), and **Security Reviewer** (security-reviewer-e960bb70) agree the 24-hour rotation names no secret, and SRE plus Devil's Advocate both note AWS Secrets Manager has no stated self-hosted equivalent.
- **Devil's Advocate** (devils-advocate-26f5d3bc) and **SRE** (sre-4591ed55) agree the remote JWKS fetch at module load is unanswered for air-gapped clusters; SRE adds the missing timeout, cooldown, and readiness-probe gating.
- **Security Reviewer** (security-reviewer-f28650f1, security-reviewer-88e6be86) and **Compliance Reviewer** (compliance-reviewer-60738b21) agree AuditDB declares no `storageEncrypted` and the internet-facing ALB declares no listener, certificate, or TLS policy.
- **Staff Engineer** (staff-engineer-0e48497a) and **SRE** (sre-ce3ed00f) agree chart 3.0.0 shipping image 2.0.0 makes `helm rollback` ambiguous to read.
- **Staff Engineer** (staff-engineer-7be51a31) and **Security Reviewer** (security-reviewer-e960bb70) agree the unused `createHash` import points at a PKCE or client-secret path the artifact does not show.
- **Staff Engineer** (staff-engineer-a6e85265) and **Compliance Reviewer** (compliance-reviewer-0264da9b) agree the SOC2 CC7.2 bullet is a conceded gap with no owner or phase, not a control.
- **Product Manager** (product-manager-8afa4313) and **Devil's Advocate** (devils-advocate-c14fdd20) agree "phased rollout" names no phase in which the old header and new body field coexist.

## Also Raised

- compliance-reviewer: `## Compliance and Audit` — compliance-reviewer-945e2535 — blocker
- compliance-reviewer: `## Compliance and Audit` — compliance-reviewer-11d25cf6 — blocker
- staff-engineer: `## Executive Summary` — staff-engineer-e358b834 — major
- sre: `## Executive Summary` — sre-9e23bbc7 — major
- product-manager: `## Executive Summary` — product-manager-4ea59697 — major
- devils-advocate: `## Executive Summary` — devils-advocate-148f3499 — major
- devils-advocate: `## Executive Summary` — devils-advocate-c14fdd20 — minor
- staff-engineer: `## Infrastructure (AWS)` — staff-engineer-0a757bf1 — major
- compliance-reviewer: `## Infrastructure (AWS)` — compliance-reviewer-60738b21 — minor
- staff-engineer: `## Compliance and Audit` — staff-engineer-a6e85265 — major
- sre: `## Compliance and Audit` — sre-9146fd25 — major
- product-manager: `## Compliance and Audit` — product-manager-2f33f059 — major
- devils-advocate: `## Compliance and Audit` — devils-advocate-9c8b821d — major
- devils-advocate: `## Compliance and Audit` — devils-advocate-39588d54 — major
- devils-advocate: `## Compliance and Audit` — devils-advocate-d1ab4133 — major
- compliance-reviewer: `## Compliance and Audit` — compliance-reviewer-49aed447 — major
- compliance-reviewer: `## Compliance and Audit` — compliance-reviewer-0264da9b — major
- sre: `## Authentication Changes` — sre-4591ed55 — major
- sre: `## Authentication Changes` — sre-81849be6 — major
- product-manager: `## Authentication Changes` — product-manager-93dcc931 — major
- devils-advocate: `## Authentication Changes` — devils-advocate-8184e616 — major
- staff-engineer: `## Authentication Changes` — staff-engineer-27944138 — minor
- staff-engineer: `## Authentication Changes` — staff-engineer-7be51a31 — nit
- product-manager: `## Helm Chart Updates` — product-manager-2c0b4487 — minor
- staff-engineer: `### values.yaml changes` — staff-engineer-0e48497a — nit
- sre: `### values.yaml changes` — sre-ce3ed00f — nit

## Raw Scorecards

- [staff-engineer.md](./staff-engineer.md)
- [sre.md](./sre.md)
- [product-manager.md](./product-manager.md)
- [devils-advocate.md](./devils-advocate.md)
- [security-reviewer.md](./security-reviewer.md)
- [compliance-reviewer.md](./compliance-reviewer.md)
