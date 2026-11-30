---
persona: security-reviewer
artifact_sha256: 9a58ec2350c509e4a26984d0d8f6cc6e209eca353dd43d6ec84eaab3beb63c5e
findings:
- target: INPUT.md:21
  claim: 'The audience check is `process.env.AUTH_AUDIENCE` passed straight into jose. When that variable is unset, jose receives `audience: undefined` and skips the `aud` check entirely, so any token the
    issuer minted for any other client or API is accepted by this gateway. The plan ships this to self-hosted and air-gapped customers who set their own environment; a missing variable fails open, not closed.'
  evidence: 'audience: process.env.AUTH_AUDIENCE,

    '
  ask: Read `AUTH_AUDIENCE` and `AUTH_ISSUER_URL` once at boot, throw if either is empty, and pass the resolved constants into `jwtVerify`. Add a test that runs `validateToken` with the variable unset and
    asserts the process refuses to start rather than accepting a token with a foreign `aud`.
  severity: blocker
  category: auth-bypass
  id: security-reviewer-fd578609
- target: INPUT.md:20
  claim: '`jwtVerify` is called with `audience` only; there is no `issuer` option and no `algorithms` allowlist. IdPs that share signing keys across tenants (the JWKS is the same for every tenant and only
    `iss` differs) will have their cross-tenant tokens accepted here because nothing compares `iss` to `AUTH_ISSUER_URL`.'
  evidence: 'const { payload } = await jwtVerify(token, JWKS, {

    '
  ask: 'Add `issuer: <resolved AUTH_ISSUER_URL>` and `algorithms: [''RS256'']` (or whatever the IdP actually signs with) to the `jwtVerify` options. Add a test that presents a token signed by the correct
    key with a different `iss` and asserts rejection.'
  severity: major
  category: auth-bypass
  id: security-reviewer-36a8d197
- target: INPUT.md:36-38
  claim: 'The ALB is created with `internetFacing: true` and no listener, certificate, HTTPS redirect, or WAF association appears anywhere in the plan. Bearer tokens from the new OAuth2 flow ride on whatever
    listener gets added later; if that is port 80, every access token is readable by anyone on the path between client and ALB.'
  evidence: 'vpc, internetFacing: true,

    '
  ask: Add the `addListener` call with an ACM certificate, `sslPolicy` set to a TLS 1.2+ policy, and an HTTP-to-HTTPS redirect listener to the CDK snippet, plus the `CfnWebACLAssociation` for the WAF. If
    those live in another stack, name the file and line so the reviewer can check the edge is actually closed.
  severity: major
  category: transport-security
  id: security-reviewer-88e6be86
- target: INPUT.md:39-44
  claim: The Aurora cluster that will hold six years of GDPR, HIPAA and PCI access logs is declared without `storageEncrypted`. CDK's `DatabaseCluster` defaults that to false when no `storageEncryptionKey`
    is supplied, so the snapshot and the underlying volumes of the audit store are unencrypted by default. No `deletionProtection` is set either, so a single `cdk destroy` or console click removes the retention
    evidence.
  evidence: 'const db = new rds.DatabaseCluster(this, ''AuditDB'', {

    '
  ask: 'Set `storageEncrypted: true` with a customer-managed `storageEncryptionKey`, `deletionProtection: true`, and an explicit `vpcSubnets: { subnetType: PRIVATE_ISOLATED }` on the `AuditDB` cluster.
    State which role has write access to it and confirm the gateway''s role is not the same role that reads it.'
  severity: major
  category: data-protection
  id: security-reviewer-f28650f1
- target: INPUT.md:120
  claim: The plan consolidates all gateway auth into OAuth2 + PKCE, but `partner-integrations` calls `/v2/api/webhooks`, an inbound endpoint that third parties hit without holding a token from our issuer.
    Either this endpoint is exempted from `validateToken` (an unauthenticated route on an internet-facing ALB) or partners break on day one. The artifact does not say which, and the consolidation makes
    the exemption the likely outcome.
  evidence: '| partner-integrations | `/v2/api/webhooks` | Integrations Team |

    '
  ask: 'Name the authentication mechanism for `/v2/api/webhooks` explicitly: HMAC signature over the raw body with a per-partner secret and a replay window, or mTLS. Show where in `src/middleware/` that
    check runs relative to the OAuth2 middleware, and add a test that an unsigned POST to `/v2/api/webhooks` is rejected.'
  severity: major
  category: auth-gap
  id: security-reviewer-73fb7072
- target: INPUT.md:86-87
  claim: The tamper-protection claim rests on an S3 bucket with Object Lock, but every other line about the audit log describes a mutable Aurora table (`AuditDB`, `accessed_at` queries at 50M rows/month).
    The store that is actually queried is the one an attacker who compromises the gateway's DB credentials can UPDATE or DELETE from. Object Lock on a copy nobody reads does not protect the trail that gets
    audited.
  evidence: 'protection via append-only S3 bucket with Object Lock.

    '
  ask: 'State which store is authoritative for PCI Req 10 and HIPAA 164.312(b). If it is Aurora, show the grant: the gateway''s DB role gets INSERT only on the audit table, no UPDATE or DELETE, and a separate
    role reads it. If it is S3, show the write path from the gateway to the locked bucket and the retention period on the lock.'
  severity: major
  category: audit-integrity
  id: security-reviewer-ee54e711
- target: INPUT.md:56-58
  claim: The PostgreSQL dependency floats on `12.x` from the public Bitnami repository and the gateway image is pinned to a mutable tag `2.0.0` with no digest. Whoever can push to `registry.internal.corp`
    or whatever resolves `12.x` at package time controls what runs in the customer's cluster, and two air-gapped installs built a week apart can run different charts with no record of which.
  evidence: 'version: "12.x"

    '
  ask: Pin the chart to an exact version and record the chart digest in `Chart.lock`; pin the gateway image by `sha256` digest in values.yaml rather than by tag. Sign the image and the chart and verify
    the signature at admission in the self-hosted profile.
  severity: minor
  category: supply-chain
  id: security-reviewer-0ab25a9d
- target: INPUT.md:27-28
  claim: 'The plan promises 24-hour automated rotation but never names the secret being rotated. The only auth code shown verifies tokens against a remote JWKS, which has no secret to rotate, and the unused
    `createHash` import hints at a PKCE or client-secret path that is not in the artifact. A rotation cadence for an unnamed secret consumed by an unshown code path is a claim without a line to check, and
    the test section confirms it: no tests for secret rotation.'
  evidence: 'The secret rotation moves from 90-day manual to 24-hour automated

    '
  ask: Name the secret (OAuth client secret, DB password, webhook HMAC key), the consumer that reads it, how that consumer picks up the new value without a restart, and how the same rotation happens in
    an air-gapped install where AWS Secrets Manager is not present. Remove the unused `createHash` import or show the PKCE code that uses it.
  severity: minor
  category: secret-handling
  id: security-reviewer-e960bb70
dropped_findings: []
---

## Summary

The load-bearing weakness is the verifier itself: `audience: process.env.AUTH_AUDIENCE` hands jose an `undefined` when the variable is missing, and jose treats that as "do not check", so a self-hosted operator who forgets one environment variable turns the gateway into something that accepts any token the issuer ever minted. The same call has no `issuer` or `algorithms` option, so the trust boundary between "our IdP signed this" and "our IdP signed this for us" is not drawn anywhere in the artifact. Around that core, the edge is an internet-facing ALB with no listener or TLS shown, the audit store is an Aurora cluster that CDK leaves unencrypted by default while the tamper-protection claim points at an S3 bucket the queries never touch, and the OAuth2 consolidation has no answer for the one endpoint (`/v2/api/webhooks`) that inbound partners cannot reach with a PKCE-obtained token.

No delegation to Codex this run. The artifact is a plan with excerpted snippets, and the only concrete file path it names is `src/auth/oauth2.test.ts`; the cross-file questions worth asking (where `validateToken` sits relative to the validation middleware, whether the webhook route is exempted) need real file paths in `src/gateway/` and `src/middleware/` that the plan does not provide. No prompt-injection content was present in the artifact.
