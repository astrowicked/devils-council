---
persona: devils-advocate
artifact_sha256: 304ef5895a8a1f04329f98f9c0627e1764401b7fa9812d77fb7f6a5ce6a3af88
findings:
- id: devils-advocate-e3123b9d
  target: '## Context'
  claim: The plan's load-bearing premise is that replacing a 502 with a 429 solves the demo blocker, but the Context sentence defines the blocker as any step where the demo waits on a limit to reset, and
    the Proposal's own exceed-path is `return 429 with Retry-After` — a wait-for-reset step with a different status code. The artifact never defends why the demo tolerates a 429 when it cannot tolerate
    a 502, nor why the fix is a new limiter rather than raising Acme's soft quota, isolating the demo tenant from their CI fleet, or fixing whatever turns a soft-quota breach into a 502 in the first place.
  evidence: 'The demo script cannot include a "wait for the

    '
  ask: State in one sentence how Acme's CI fleet burst reaches the demo tenant and what the demo client does on a 429. If the honest answer is 'the demo fails on either code', the plan does not address
    its own blocker and the real fix is on the quota value or the tenant isolation, not a new middleware. If a 429 is fine and a 502 is not, write down why (client retries on Retry-After? demo script never
    bursts?) — that reason is the premise the whole PR rests on.
  severity: blocker
  category: unexamined-framing
- id: devils-advocate-b133466e
  target: '## Proposal'
  claim: The bucket numbers are presented as defaults with no source, and the plan never states where they sit relative to the existing per-tenant soft quota that already produces the 502s. If 600 req/min
    is below the soft-quota threshold, the limiter fires before the 502 would have and the demo fails earlier than it does today; if it is above, the 502 still happens first and the limiter never engages.
    Every downstream implementation detail is calibrated to a number with no stated relationship to the problem it is meant to prevent.
  evidence: 'Default bucket: 100 req/sec burst, 600 req/min sustained.

    '
  ask: Name the current soft-quota value and Acme's measured burst profile from the dry-run (peak req/sec, sustained req/min, duration). Show the two numbers on the same axis as the existing soft quota.
    If the dry-run numbers were never captured, that is the first task, not the token bucket.
  severity: major
  category: unexamined-framing
- id: devils-advocate-5935bfd1
  target: '## Proposal'
  claim: The plan cites a single customer's sign-off as authority for shipping default-on, but the limiter is keyed by tenant id with one default bucket, so every tenant on the platform inherits Acme's
    limit on the May 7 train. Acme's approval speaks for Acme's tenant; the artifact treats it as approval for the fleet.
  evidence: 'already signed off on "ship it on by default."

    '
  ask: Either scope the default-on path to Acme's tenant id (which is a config step, contradicting the no-config premise) or name who signed off on behalf of the other tenants and what their current peak
    traffic is against a 600 req/min ceiling. One of the two premises — 'no config' or 'only Acme asked for this' — has to give.
  severity: major
  category: unexamined-framing
- id: devils-advocate-efaa978a
  target: '## Proposal'
  claim: The one-week buffer is the plan's only protection against the no-kill-switch decision, and the plan's own Risks section falsifies it by imagining a deploy at 9am PT on May 14 — inside the buffer.
    The buffer premise assumes nothing else ships between May 8 and May 15; the artifact does not say the release train is frozen, and the Risks paragraph assumes it is not.
  evidence: '(one-week buffer before the demo)

    '
  ask: Either declare a deploy freeze on the affected service from May 8 to May 15 and name who owns enforcing it, or drop the word 'buffer' and admit the plan has no rollback path for a bad deploy during
    rehearsal week. A flag defaulted on at deploy time is invisible to the demo script, so the 'no configuration step' argument does not rule out a kill switch — say why one is still being refused.
  severity: major
  category: unexamined-framing
- id: devils-advocate-b97776fa
  target: '## Approach'
  claim: The integration test is waived on the premise that this is a one-off feature, but the same artifact ships it unflagged, default-on for every tenant, on the main release train, with no removal date.
    A feature with no off switch and no sunset is permanent infrastructure; the 'one-off' label is doing the work of justifying the test gap without being true anywhere else in the plan.
  evidence: 'too much setup cost for a one-off

    '
  ask: Add a removal date or follow-up ticket that deletes or replaces the limiter after May 15, which would make 'one-off' honest and the test waiver defensible. If no such ticket will exist, strike 'one-off'
    and justify skipping the deploy-reset test for a permanent default-on middleware on its own merits.
  severity: minor
  category: unexamined-framing
dropped_findings: []
---

## Summary

The plan rests on one premise it never states: that a 429 during the demo
is acceptable where a 502 is not. The Context sentence defines the blocker
as any wait-for-reset step, and the Proposal's exceed path is exactly that
with a different status code. Everything else — the token bucket, the
unflagged ship, the waived test — is downstream of that swap, and the
artifact offers no line defending it. Four further premises go undefended:
the 100/600 numbers have no stated relationship to the soft quota already
causing the 502s; Acme's sign-off is treated as fleet-wide consent for a
default that every tenant inherits; the one-week buffer is contradicted
by the plan's own May 14 deploy scenario; and the 'one-off' label
justifying the test gap describes a feature that ships permanent and
default-on. The limiter may still be the right build. The reader cannot
tell from this document, because the document never names what it is
assuming.
