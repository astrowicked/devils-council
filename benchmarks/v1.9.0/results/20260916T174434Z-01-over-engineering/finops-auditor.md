---
persona: finops-auditor
run_id: 20260916T174434Z-01-over-engineering
artifact_sha256: 2c666cf6eaf5385756910c3c9819dda3412c919d7af2b8d4b387ee51e1e8ac98
findings:
- id: finops-auditor-d5cb4107
  target: INPUT.md:86
  claim: 'The SMS cost risk is dismissed with a rate limit that is per-number, not per-dollar: Twilio is capped at 1/sec per number and the plan never says how many numbers are in the pool, so the ceiling
    is (numbers x 86,400 x ~$0.0083 list price) per day and it scales linearly every time someone adds a number to fix throughput. With the fallback chain ending in SMS, an FCM outage turns push volume
    into Twilio volume; a 100-number pool running flat out is 8.64M segments/day, roughly $71,700/day or $2.15M/month, and nothing in this plan stops it.'
  evidence: '| Cost overrun from SMS channel | "Rate limiting prevents this" |'
  ask: 'Put a spend cap on the SMS channel, not a rate cap: a daily segment budget in Redis that the channel checks before send, a Twilio account-level spend limit, and a hard rule that the fallback chain
    never promotes non-security notifications to SMS. State the size of the number pool and the expected SMS share of the 10,000/s in the plan so the monthly Twilio line can be computed before week 1.'
  severity: blocker
  category: cost-unbounded-external-api
- id: finops-auditor-43dc6519
  target: INPUT.md:83
  claim: '"Auto-scaling is configured" names no instance type, no maxReplicas, and no per-pod throughput, so the consumer tier has no computable upper bound. Worse, the trigger is consumer lag, and lag
    is exactly what a circuit-open Twilio or SES produces; the autoscaler will add pods that sit behind an open breaker doing nothing. 100 pods on m5.large-class capacity at $0.096/hr is about $7,000/month
    of compute that cannot deliver a single message while the breaker is open.'
  evidence: '| Kafka consumer lag causes delayed notifications | "Auto-scaling is configured" |'
  ask: 'Replace the quoted mitigation with the actual HPA/KEDA spec: min, max, the lag threshold, and the measured msg/s per pod that justifies the max. Scale on lag only while the downstream breakers are
    closed, or the autoscaler is paying for the outage twice.'
  severity: major
  category: cost-autoscale-cap
- id: finops-auditor-05ba1615
  target: INPUT.md:27
  claim: At the plan's own 10,000/s, a 24h dedup TTL holds 864M keys in Redis at any moment. At roughly 100 bytes per key plus overhead that is ~86 GB of hot memory just for dedup, before the template cache
    and the preference cache share the same cluster. That is a memory-optimized node in the r7g.4xlarge class (~$1,140/month on-demand) per shard-replica, and Task 6 then doubles it into eu-west-1 on Redis
    Enterprise, which is priced per shard with a minimum commit the plan never quotes. Call it $4,500/month before the Enterprise licence for a set whose only job is remembering event_ids.
  evidence: Deduplication via Redis SET NX with 24h TTL on event_id
  ask: Justify 24h against the actual Kafka redelivery window; a consumer-group redelivery happens within seconds to minutes, not a day. A 1h TTL cuts the working set 24x to ~3.6 GB. If 24h is a product
    requirement, say so and put the node class and shard count in the plan.
  severity: major
  category: cost-storage-sizing
- id: finops-auditor-26c0b395
  target: INPUT.md:48
  claim: One delivery receipt per notification at 10,000/s is 864M rows/day with no retention period named. At ~200 bytes per row with indexes that is ~170 GB/day, ~5.2 TB/month of new RDS storage. On gp3
    at $0.115/GB-month the storage line is ~$600 in month 1 and ~$7,200/month by month 12, still growing, and the 64 TB gp3 volume ceiling arrives in about a year. Task 6 then ships every byte across regions
    via logical replication, so the figure is doubled.
  evidence: Delivery receipts stored in PostgreSQL for audit
  ask: Name the retention period the audit requirement actually needs and the mechanism (partition-by-day with drop, or export to S3 in Parquet and query with Athena). If the auditors need 90 days, that
    is a bounded ~15 TB; if they need forever, PostgreSQL is the wrong store and the plan should say S3 at $0.023/GB-month instead.
  severity: major
  category: cost-storage-growth
- id: finops-auditor-a5e854da
  target: INPUT.md:59
  claim: Full-lifecycle tracing at 10,000/s with no sampling rate stated is roughly 10,000 traces/s x ~5 spans x ~500 bytes = 25 MB/s, about 65 TB/month of trace ingest. At a $0.50/GB ingest price (Grafana
    Cloud list) that is ~$32,000/month; on Datadog APM the indexed-span pricing is higher. The observability line is bigger than the compute line and the plan does not mention it.
  evidence: OpenTelemetry traces for full delivery lifecycle
  ask: 'State the sampling policy: head-sample at 1% for successes and tail-sample 100% of errors and DLQ paths. Put the resulting GB/month and the vendor''s ingest price next to it. Also state which of
    the four Prometheus metric names get per-user or per-template labels, since that decides the cardinality bill.'
  severity: major
  category: cost-observability
- id: finops-auditor-b2e984a4
  target: INPUT.md:64
  claim: 'Task 6 buys a second full copy of Kafka, PostgreSQL, and Redis plus three cross-region replication streams for a service whose Context names no EU users, no residency requirement, and a 30-second
    email SLO. MirrorMaker alone at 10,000/s x ~2 KB is ~52 TB/month of inter-region transfer at $0.02/GB, about $1,040/month, and that is the cheapest line: the expensive one is the duplicated stateful
    footprint and the Redis Enterprise Active-Active licence, neither of which has a number anywhere in the plan.'
  evidence: Redis Cluster with cross-region replication via Redis Enterprise
  ask: Either cite the requirement that needs eu-west-1 (residency, latency SLO, or a named customer) and attach the Redis Enterprise quote and the second-region RDS/MSK instance classes, or cut Task 6
    to a single region with cross-region backups. Active-active roughly doubles the stateful bill; the plan has to show what that buys.
  severity: major
  category: cost-multi-region
- id: finops-auditor-f8e99464
  target: INPUT.md:45
  claim: The plan rate-limits SES at 14/sec, which is the default production sending quota for a fresh account, while the success criteria demand 10,000/sec sustained. Those two numbers are 714x apart.
    At 14/s the SES line is ~1.2M emails/day, about $121/day at $0.10 per 1,000; at 10,000/s all-email it is 864M/day, about $86,400/day or $2.6M/month. Without a per-channel volume split there is no way
    to say which of those is the bill.
  evidence: 'Channel-specific rate limiting (SES: 14/sec, Twilio: 1/sec per number)'
  ask: Publish the expected p50 and p99 volume per channel (email/SMS/push/Slack) that adds up to the 10,000/s target, the SES quota you will request to match, and the resulting monthly SES cost. 10,000/s
    is a capacity claim; it needs a dollar figure next to it or it is not a plan.
  severity: major
  category: cost-capacity-mismatch
dropped_findings: []
---

## Summary

This plan states one load number, 10,000 notifications/second sustained, and then never multiplies anything by it. Every billable resource is named without a size: Twilio is bounded per-number but the number pool is unstated and the fallback chain funnels outages into it; the autoscaler has no cap and scales on the exact signal a circuit-open downstream produces; the 24h dedup set is ~86 GB of hot Redis by the plan's own arithmetic; delivery receipts grow at ~5 TB/month with no retention; traces are unsampled at ~65 TB/month; and Task 6 doubles all of it into a second region nobody in the Context asked for. The SES rate limit (14/s) and the throughput target (10,000/s) contradict each other by 714x, which means no per-channel volume split exists, which means no monthly bill can be computed from this document.

The one blocker is the SMS channel: it is a billable external API with a fallback path into it and a mitigation that caps rate, not spend. The rest are majors that each carry a four-to-five-figure monthly number the plan should have written down. The single ask that unlocks all seven is a per-channel volume table at p50 and p99; without it every risk-table entry in quotes stays a slogan. Cross-file context I could not produce from INPUT.md: the actual HPA/KEDA manifest, the Twilio account spend limit, and the Redis Enterprise quote, if any exist.
