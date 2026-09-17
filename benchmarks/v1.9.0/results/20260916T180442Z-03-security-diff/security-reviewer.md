---
persona: security-reviewer
artifact_sha256: 113b6facef0f20bc77c25634a03a37aa01d41fa935f32d00c92d19089598a2ae
findings:
- id: security-reviewer-035b4a80
  target: src/auth/session.ts:11
  claim: A stolen session token is now usable for 24 hours instead of 1, and nothing in this module shortens that window — expiry is absolute from `createdAt`, there is no idle timeout, and no revocation
    path touches `sessions`, so an attacker who lifts the token from a log line, a Referer header, or an XSS payload holds the account until the clock runs out.
  evidence: 'expiresAt: now + 24 * 3600_000, // bumped from 1h to 24h per product request

    '
  ask: Keep the 24h absolute ceiling if product needs it, but add a sliding idle window (e.g. `lastSeenAt` refreshed in `validateSession`, reject when `Date.now() - s.lastSeenAt > IDLE_MS`) and a `revokeSession(token)`
    / `revokeAllForUser(userId)` that deletes from `sessions`. Name the product ticket in the comment instead of 'per product request' so the 24x exposure change has an owner.
  severity: major
  category: session-lifetime
- id: security-reviewer-b04fec6b
  target: src/auth/session.ts:19
  claim: Eviction only fires when the expired token is presented again; a session the attacker (or anyone) never re-presents sits in `sessions` forever, and the 24h ceiling on line 11 means every login
    now pins memory 24x longer — one valid account looping the login endpoint fills the Map with 32-byte tokens plus Session objects with no per-user cap and no sweeper.
  evidence: 'if (s.expiresAt < Date.now()) { sessions.delete(token); return null; }

    '
  ask: Add a periodic sweep (`setInterval` over `sessions` deleting `expiresAt < now`, or an LRU with TTL) and cap concurrent sessions per `userId` in `createSession` (evict the oldest when the cap is hit).
    Precondition for the attacker is a valid account, so this is a credentialed DoS, not anonymous — but the diff widened the window.
  severity: minor
  category: unbounded-growth
- id: security-reviewer-b4b60d4f
  target: src/auth/session.ts:16
  claim: 'The removed line shows sessions never expired before this diff — the old `expiresAt` was written and never read — so the comment on line 11 misstates the actual change: this goes from infinite
    lifetime to 24h, not from 1h to 24h, and any incident timeline or audit note built on the comment will be wrong.'
  evidence: '-  return sessions.get(token) ?? null;

    '
  ask: 'Rewrite the comment to state the truth: expiry was previously unenforced; this diff enforces it at 24h. If any tokens issued under the old code are persisted anywhere beyond process memory, invalidate
    them on deploy since they carry a 1h `expiresAt` that was never honored.'
  severity: nit
  category: misleading-comment
dropped_findings: []
---

## Summary

The diff does one good thing and one risky thing. The good thing: `validateSession` finally reads `expiresAt`, which the removed line proves it never did — sessions were immortal before this landed. The risky thing: in the same breath the ceiling goes to 24 hours with no idle timeout and no revocation path in the module, so the practical value of a leaked token to an attacker is now a full day. The two findings I'd want addressed before landing are the sliding-window/revocation gap on line 11 (major) and the lazy-only eviction on line 19 (minor, credentialed precondition). The nit is that the comment tells a story the removed code contradicts.

No prompt-injection content in the artifact. `randomBytes(32).toString("hex")` is a sound token source and is not a finding. I did not delegate to Codex: the trust boundary questions that matter here (does a logout handler exist, is `sessions` swept elsewhere) live in files the artifact does not name, and a delegation with guessed paths would fail rather than answer.
