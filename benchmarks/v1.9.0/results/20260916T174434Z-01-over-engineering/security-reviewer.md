---
persona: security-reviewer
artifact_sha256: 2c666cf6eaf5385756910c3c9819dda3412c919d7af2b8d4b387ee51e1e8ac98
findings:
- target: INPUT.md:77
  claim: 'Handlebars strict mode does not prevent template injection; it throws on lookups of undefined properties. The plan''s only named control for template injection is therefore the wrong control,
    and the surface it is supposed to cover is large: a Template preview API that accepts caller-supplied data, a Liquid fallback parser that has no strict mode at all, and custom helpers reachable from
    any template that enters either engine. The template API is also fronted by Route53 latency-based routing, which puts it on public DNS. An attacker who reaches the preview API with a body that fails
    Handlebars parsing lands in the Liquid fallback with no stated restriction on tags or filters.'
  evidence: '- Template injection prevention via Handlebars strict mode

    '
  ask: 'Replace the strict-mode bullet with the actual control: templates are code, never accepted from a request body; the preview API takes a template *id* plus data, and the data is passed as a context
    object only (no `{{{triple-stash}}}` in any template, `noEscape` never set). Delete the Liquid fallback or run it with a fixed allowlist of tags/filters and no filesystem/include tags. Name the authn
    on the preview API (which principal, which token) and remove it from public DNS if it is not meant to be internet-reachable.'
  severity: blocker
  category: template-injection
  id: security-reviewer-3db0ffa5
- target: INPUT.md:14
  claim: 'Nothing in the plan authenticates or authorizes a producer to the notifications.v1 topic, and nothing binds a producer to the user_ids or event types it may emit. TLS 1.3 is transport encryption,
    not producer authorization. Any principal with write on the topic (every API server, any compromised service in the same Kafka ACL scope) can emit a password-change or security-alert notification to
    any user from the platform''s legitimate sender identity, which is the exact channel users are told to trust. The do-not-disturb override compounds this: if security-critical is a field the producer
    sets, the same forged event also bypasses quiet hours and channel preferences.'
  evidence: 'API servers → Kafka topic (notifications.v1) → Notification Service → Delivery channels

    '
  ask: Specify Kafka ACLs per producing service (SASL/mTLS principal per producer, write on notifications.v1 only), a schema-registry-enforced event schema that carries the producer principal, and a server-side
    allowlist mapping producer -> permitted event types. Derive the security-critical flag from the event type in that allowlist, never from a field on the event.
  severity: major
  category: missing-authz
  id: security-reviewer-55a2976a
- target: INPUT.md:27
  claim: SET NX on a producer-chosen event_id means first writer wins for 24 hours. An attacker who can enqueue an event (see the topic-authz finding) and predict or replay a legitimate event_id publishes
    a throwaway event first; the real password-changed or new-login alert then hits the dedup key and is silently dropped. The dedup mechanism becomes a denial-of-notification primitive aimed precisely
    at the alerts this service exists to deliver.
  evidence: '- Deduplication via Redis SET NX with 24h TTL on event_id

    '
  ask: Key dedup on HMAC(producer_principal, event_id) computed inside the consumer, mandate UUIDv4 event_ids in the schema (reject anything else), and emit a metric plus alert on dedup hits for security-critical
    event types, since a suppressed security alert is the attacker's goal, not a benign duplicate.
  severity: major
  category: dedup-poisoning
  id: security-reviewer-54561706
- target: INPUT.md:86
  claim: 'The SMS cost mitigation cites a rate limit that does not bound the attack. `Twilio: 1/sec per number` is a per-sending-number provider limit; it is not a per-recipient or per-producer limit. One
    sending number at 1/sec delivers 86,400 billable SMS per day, all of which can target a single victim phone number (SMS bombing) or be spread across premium-rate destinations. The rate limit caps burst,
    not spend, and caps nothing per attacker.'
  evidence: '| Cost overrun from SMS channel | "Rate limiting prevents this" |

    '
  ask: Add per-recipient limits (N SMS per phone number per hour, with security-critical exempt only for the allowlisted event types), per-producer daily quotas, a destination-country allowlist at the Twilio
    account level, and a hard daily spend cap with a PagerDuty alert. Replace the quoted row with those numbers.
  severity: major
  category: abuse-cost
  id: security-reviewer-08e92d58
- target: INPUT.md:9
  claim: The plan names a Slack webhook delivery channel but never names where the webhook URL comes from. If it is a per-user or per-tenant preference, the delivery worker will POST to an attacker-supplied
    URL from inside the VPC, with network reach to Redis, PostgreSQL, the IMDS endpoint, and the Vault listener the same process authenticates to with an AppRole. That is SSRF from a process holding channel
    credentials.
  evidence: 'delivers via email (SES), SMS (Twilio), push (FCM), and Slack webhook.

    '
  ask: State the source of the webhook URL. If any part of it is user- or tenant-supplied, pin the host to hooks.slack.com, resolve-then-connect with private/link-local ranges rejected, disable redirects,
    and route it through an egress proxy with a hostname allowlist. If it is operator-configured only, say so and name where it is stored.
  severity: major
  category: ssrf
  id: security-reviewer-ba365301
- target: INPUT.md:76
  claim: The PostgreSQL encryption claim covers one of at least five stores the recipient PII and rendered content pass through. The same email addresses, phone numbers, and message bodies sit in plaintext
    in the Kafka topic (and are copied cross-region by MirrorMaker 2, US<->EU), in the 5-minute Redis preferences cache (replicated by Redis Enterprise), in the DLQ for poison messages, and in OpenTelemetry
    traces that span the `full delivery lifecycle`. Trace storage has a wider reader population than the PostgreSQL role, so the trace path is the one that leaks first.
  evidence: '- PII fields encrypted at rest in PostgreSQL using application-level encryption

    '
  ask: List every store the event payload touches (Kafka, MirrorMaker target topic, DLQ, Redis, traces, logs) and state for each either the encryption/scoping control or the scrub. For OTel, name the attribute
    allowlist (event_id, channel, status codes only; no recipient addresses, no rendered subject). For the DLQ, state retention and who can read it.
  severity: major
  category: pii-exposure
  id: security-reviewer-5c35b307
- target: INPUT.md:74
  claim: Credentials are fetched once at startup and the risk table says rotation is automatic; those two statements contradict each other. Vault only rotates dynamic secrets it issues; Twilio, FCM, and
    Slack webhook credentials are static API keys in KV that Vault cannot rotate, and a value read at startup stays in process memory until the pod restarts. The plan also never says how the AppRole SecretID
    reaches the pod; if it is an env var in the pod spec, anyone with read on the Deployment holds the key to every channel credential.
  evidence: '| Credential rotation during delivery | "Vault handles credential rotation automatically" |

    '
  ask: Use the Vault Agent sidecar or Kubernetes auth (service-account JWT, no long-lived SecretID) and lease-driven re-read for anything Vault can issue dynamically (SES via the AWS engine). For the static
    provider keys, state the rotation runbook and the in-process reload path, and delete the quoted risk row.
  severity: major
  category: secret-handling
  id: security-reviewer-2e35991c
- target: INPUT.md:33
  claim: Whoever can write to the template bucket controls the content of every password-change and security-alert message the platform sends, and the preview API and A/B framework both imply write paths
    into that bucket. S3 versioning gives rollback after the phish has gone out; it is not an authorization control. The plan names no writer principal and no review step between an object PUT and cache
    invalidation pushing the new template to production rendering.
  evidence: '- Handlebars templates stored in S3 with versioning

    '
  ask: Name the single writer principal (a CI role, not a human or the service), require templates to land via a reviewed PR that the pipeline uploads, deny `s3:PutObject` to every other principal in the
    bucket policy, and gate the S3-event cache invalidation on an object tag the CI role alone can set.
  severity: major
  category: supply-chain
  id: security-reviewer-14523df4
dropped_findings: []
---

## Summary

The Security section is four category names and the Risks table is five quoted reassurances; neither cites a line an attacker would take, so the plan is waving its hands on security. Reading the architecture for the actual trust boundaries turns up one control that is factually wrong (Handlebars strict mode is not a template-injection defense, and the Liquid fallback plus a public-DNS preview API sit behind it) and one boundary that is simply absent: nothing authorizes a producer to the Kafka topic or binds it to a user_id or event type, which makes forged security alerts, dedup-key poisoning of real alerts, and unbounded SMS spend all reachable from the same starting position.

The remaining findings are the gaps between what the plan claims and what the listed components do: rotation is claimed for static provider keys read once at startup, PII encryption is claimed for one store while the payload sits in plaintext in four others including full-lifecycle traces, the Slack webhook destination has no stated source, and the template bucket has no named writer. No delegation to Codex: this is a plan with no code to scan.
