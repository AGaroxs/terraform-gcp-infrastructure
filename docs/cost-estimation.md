# Cost estimation and controls

**Phase 1 creates no cloud resources.** No deployment price has been measured. An empty project, personal free-tier eligibility or idle web services are unreliable estimates for a running stack.

## Build a monthly estimate

Use the [Google Cloud Pricing Calculator](https://cloud.google.com/products/calculator) for each environment. Record the pricing date, region, currency, billing model, storage class, operating hours and traffic assumptions. Produce an expected case and a peak case. Price without discounts first, then show applicable credits separately.

| Cost driver | Estimate per environment | Control to evaluate |
| --- | --- | --- |
| [Cloud SQL](https://cloud.google.com/sql/pricing) | Configured instance hours at the selected edition, tier and availability rate, plus provisioned disk, backups, recovery logs and transfer | Start with the smallest supported tier that meets the workload. Review disk growth, backup retention and HA premiums. |
| [Cloud Run](https://cloud.google.com/run/pricing) | For each service, billable vCPU-seconds and GiB-seconds at the chosen billing rates, request charges if applicable and minimum instance idle time | Start at zero minimum instances. Test concurrency, startup latency and upper scaling bounds. Count proxy and API work separately. |
| [Cloud Storage](https://cloud.google.com/storage/pricing) | Average GiB-months for live, noncurrent and soft-deleted objects, operations, retrieval and transfer | Set separate lifecycle rules for data and state. Never expire live state. |
| [Artifact Registry](https://cloud.google.com/artifact-registry/pricing) | Retained image layers, transfer and any enabled scanning | Dry-run cleanup rules. Protect deployed and rollback digests. |
| [Networking](https://cloud.google.com/vpc/network-pricing) | Transfer by source and destination, cross-region traffic, optional NAT or connector costs | Co-locate services and use Direct VPC egress for private ranges. Check internet egress separately. |
| [Secret Manager](https://cloud.google.com/secret-manager/pricing) | Active versions, replication locations and access operations | Retire old versions safely after rotation. Avoid redundant reads. |
| [Observability](https://cloud.google.com/stackdriver/pricing) | Ingested and retained logs, billable metric volume, alerting and uptime checks | Filter noisy diagnostics, constrain label cardinality and preserve required audit evidence. |

For a 30-day scenario, an always-on database contributes **720 instance-hours**. Three equivalent environments contribute **2,160 instance-hours** before disk, backups or HA pricing. Recalculate with actual calendar hours and distinct tiers. A Cloud Run minimum of zero does not eliminate this baseline.

Use the following worksheet in a private planning record. Fill every row before enabling billable resources. Count shared charges once and avoid double-counting transfer across products.

| Environment | Expected monthly cost | Peak monthly cost | Budget and currency | Owner and review date |
| --- | --- | --- | --- | --- |
| Development | TBD | TBD | TBD | TBD |
| Staging | TBD | TBD | TBD | TBD |
| Production | TBD | TBD | TBD | TBD |

Total monthly forecast = sum of environment estimates + shared costs + explicit contingency. Include any external CI minutes and artifact storage separately. Compare the first full month of billing to assumptions by project, service and environment label.

## Capacity and reliability

Development can defer SQL until a database-backed test is needed. Staging should reproduce the production topology at lower capacity where feasible. Set production HA, minimum instances, backup windows and retention from agreed availability, recovery and latency objectives. Record the reliability trade-off for any savings.

For the backend, model **concurrent revisions × instances per revision × workers per instance × maximum pool size**, including overflow. Reserve additional database connections for administration, migrations and transient scaling. For example, two revisions with three instances, two workers and four connections each could consume 48 connections before reserves. The [Phase 3 budget](phase-3-review.md#connection-and-address-budget) adds explicit reserves and compares both revision limits with the proposed SQL tier. Verify the actual database limit and load-test. [Cloud Run maximum instances](https://cloud.google.com/run/docs/configuring/max-instances) can be exceeded briefly.

## Alerts and response

Before a first authorized deployment, require an owner and an initial project-scoped monthly alerts-only budget. Phase 6 will formalize and test the monitoring setup. Use one budget per project and verify recipients. A notification can arrive late. [Alerts-only budgets](https://cloud.google.com/billing/docs/how-to/budgets) do not automatically stop spending.

| Suggested threshold | Response |
| --- | --- |
| 50% actual | Owner compares spend with elapsed month and service mix. |
| 80% actual or 100% forecast | Review recent revisions, scaling, database growth, transfer and log spikes. Defer optional tests. |
| 100% actual | Notify the billing owner and service owner, investigate immediately and agree on safe containment. |

Verify the destination with a controlled notification and record delivery. Review monthly and after changes to regions, scaling or retention. Never automatically disable billing, delete data or interrupt production in response to an alert. Check [cleanup policy dry runs](https://cloud.google.com/artifact-registry/docs/repositories/cleanup-policy) before pruning images.
