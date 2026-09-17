---
persona: product-manager
artifact_sha256: 304ef5895a8a1f04329f98f9c0627e1764401b7fa9812d77fb7f6a5ce6a3af88
findings:
- target: '## Proposal'
  claim: The one named stakeholder commitment in this plan is Acme's May 15 demo, and the plan's own Risks section says the chosen deploy shape can take that demo's rehearsal down. Shipping with no flag
    and no kill switch means the only way to undo a bad limiter after May 7 is another release-train deploy, which is the exact event the Risks section names as the failure. The design chosen to protect
    the named customer is the design that puts the named customer's commitment at risk, and nobody in the plan owns that tradeoff.
  evidence: 'No feature flag. No kill switch. No staged rollout. The deploy window is

    '
  ask: Name the person who signed for 'no kill switch' against the demo commitment. If it was the Acme onboarding team, quote them; a customer signing off on 'on by default' is not the same as signing off
    on 'no way to turn it off before your demo'. Add a runtime kill switch (env var or config read at request time) so a rollback on May 14 is a config flip, not a redeploy through the release train.
  severity: blocker
  category: business-alignment
  id: product-manager-d25fae9e
- target: '## Proposal'
  claim: The limiter is keyed by tenant id with one default bucket, so every tenant other than Acme gets hard 429s on May 7 without having asked for anything. The only sign-off cited is 'the customer team',
    which is either Acme (who cannot consent on behalf of other tenants) or our own CS team (unnamed, no ticket). Neither is a stakeholder for the existing tenants whose CI fleets burst above 100 req/sec
    today and currently get served.
  evidence: 'already signed off on "ship it on by default."

    '
  ask: Say which team signed off and link the ticket or thread. Then produce the list of tenants whose observed p99 burst exceeds 100 req/sec or 600 req/min over the last 30 days; each one is a stakeholder
    who gets a behaviour change with no notice. Name who owns the comms to them before May 7, or scope the hard limit to Acme's tenant id only and leave the default bucket unset.
  severity: major
  category: business-alignment
  id: product-manager-22b46c29
- target: '## Context'
  claim: The customer signal is 502s when Acme's CI fleet exceeds the soft quota. The proposal answers with a 429 plus Retry-After, which is a 'wait for the rate-limit to reset' step by another name unless
    Acme's actual burst fits inside 100 req/sec and 600 req/min. The plan cites no measurement of Acme's dry-run traffic, so the thresholds are engineering picks wearing a customer label, and nothing here
    shows Acme asked for a limiter rather than headroom.
  evidence: '- Default bucket: 100 req/sec burst, 600 req/min sustained.

    '
  ask: Attach Acme's dry-run request rate (peak req/sec and sustained req/min) and state whether it fits under the default bucket. If it does not, the demo still fails, just with a 429 instead of a 502.
    If the real ask from the onboarding team is 'do not 502 us', say so and evaluate raising the soft quota for Acme's tenant against building a new middleware.
  severity: major
  category: business-alignment
  id: product-manager-21a63416
- target: '## Approach'
  claim: Calling a permanent, unflagged, all-tenant middleware a 'one-off feature' is how the deploy-reset test got waived. The feature is one-off for Acme's demo; it is a standing product behaviour for
    every other paying tenant from May 7 onward, and no owner is named for it after May 15.
  evidence: 'for the deploy-reset behavior (too much setup cost for a one-off

    '
  ask: Name who owns the limiter after the demo and whether it stays on. If it is genuinely one-off, put a removal date and owner in the plan. If it stays, drop the 'one-off' justification for skipping
    the deploy-reset test and treat it as the platform feature it is.
  severity: minor
  category: business-alignment
  id: product-manager-63ba4d83
dropped_findings: []
---

## Summary

This plan does the rare thing of naming its stakeholder with a dollar figure and a date, and then undermines that stakeholder with its own decisions. Acme's commitment is a May 15 demo; the plan ships with no kill switch through a release train the Risks section itself says can take the rehearsal down. That is the blocker. Behind it, the limiter is all-tenant and default-on, signed off by an unnamed "customer team" that has no standing for the other tenants who will start receiving 429s, and the 100/600 thresholds have no measurement of Acme's actual burst behind them, so the plan cannot show the demo passes even if everything deploys cleanly. The "one-off" framing is what let the integration test get waived for a change that is permanent for everyone except the one customer it was built for.
