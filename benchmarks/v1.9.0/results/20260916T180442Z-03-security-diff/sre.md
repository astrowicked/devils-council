---
persona: sre
artifact_sha256: 113b6facef0f20bc77c25634a03a37aa01d41fa935f32d00c92d19089598a2ae
findings:
- id: sre-29cbf937
  target: src/auth/session.ts:validateSession
  claim: Expiry is enforced only on the read path, so a session that is created and never validated again is never deleted; with the lifetime now 24h the map holds every abandoned login until the process
    restarts, and the OOM is the wake-up call, not an alert.
  evidence: 'if (s.expiresAt < Date.now()) { sessions.delete(token); return null; }

    '
  ask: 'Add a periodic sweeper (or an LRU/TTL-bounded store) and state the bound: at your daily login count times roughly 200 bytes per record (64-char hex token + userId + two timestamps), how many MB/day
    does the map grow when nobody comes back, and at what heap size does the pod get killed? Emit `sessions.live` as a gauge so the on-call sees the slope before the OOMKill.'
  severity: major
  category: blast-radius
- id: sre-ff2fbb68
  target: src/auth/session.ts:createSession
  claim: The product was promised 24h sessions but the store is an in-process Map, so the real session lifetime is min(24h, time-to-next-deploy); every deploy and every crash logs out 100% of users and
    the customer files the 'I keep getting logged out' ticket before any of our signals fire.
  evidence: 'expiresAt: now + 24 * 3600_000, // bumped from 1h to 24h per product request

    '
  ask: 'Put the deploy cadence next to the TTL: if this service deploys N times a day, say so in the PR and tell product the 24h promise cannot be met without externalising `sessions`. Name the pager rotation
    that owns the resulting logout-spike tickets and link the runbook entry that says ''expected after deploy''.'
  severity: major
  category: blast-radius
- id: sre-fd2467e9
  target: src/auth/session.ts:validateSession
  claim: Extending the token lifetime 24x adds no out-of-band revocation lever; when security says 'kill user X's sessions now' at 3am the only tool is a process restart, which is a 100%-of-users blast
    radius to revoke one account.
  evidence: 'const s = sessions.get(token);

    '
  ask: Ship `revokeSessionsForUser(userId)` (and a global epoch bump) alongside the TTL increase, and write the incident runbook step that calls it. If that is out of scope, keep the TTL at 1h until it
    lands; the 24h lifetime should not merge ahead of its kill switch.
  severity: major
  category: incident-response
- id: sre-cd019bfc
  target: src/auth/session.ts:validateSession
  claim: The new expired-token branch returns the same null as an unknown token, so a post-deploy 401 spike cannot be split into 'expired', 'never existed', or 'map wiped by restart' from any dashboard;
    the on-call is left diffing timestamps by hand.
  evidence: 'if (!s) return null;

    '
  ask: Increment `session.validate.reject{reason=expired|unknown}` on each null path and `session.validate.ok` on the hit path. One label is the difference between silencing the page and escalating it.
  severity: minor
  category: observability
- id: sre-cd9acf44
  target: src/auth/session.ts:createSession
  claim: The TTL is a hard-coded literal justified by a comment, so undoing the product decision is a code change plus a redeploy, and that redeploy itself wipes every live session; there is no rollback
    path that does not cost 100% of logged-in users.
  evidence: '// bumped from 1h to 24h per product request

    '
  ask: Read the TTL from config/env with 1h as the default and link the actual product ticket in place of 'per product request'. Then the rollback is a config flip, not a deploy, and the change owner is
    findable at 3am.
  severity: minor
  category: rollback
dropped_findings: []
---

## Summary

The diff itself is small; the operational story around it is not. Two of the three wake-ups here are created by the 24h bump landing on an in-process Map: the map now retains abandoned logins for as long as the process lives because expiry only runs on the read path, and the promised 24h lifetime is silently capped by deploy cadence, so users get logged out on every rollout and nobody has a runbook entry that says this is expected. The third is the missing kill switch: 24x the exposure window with no way to revoke a single user short of restarting the process and logging out everyone.

The two minors are what make the majors diagnosable. Without a reject-reason label the on-call cannot tell an expiry storm from a restart wipe, and without the TTL in config the only rollback is a deploy that reproduces the exact symptom being rolled back. I would hold the TTL at 1h until the revocation path and the sweeper exist; the product request can be honoured the day those land.
