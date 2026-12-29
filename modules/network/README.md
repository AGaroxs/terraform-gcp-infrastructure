# VPC and private services access

This child module creates a custom-mode VPC with regional dynamic routing, one IPv4 backend subnet, an internal peering allocation, two egress rules and a protected Service Networking connection. It owns the private services access (PSA) connection for this VPC. It creates no Cloud SQL instance, Cloud Run service, IAM binding, API enablement or state backend.

## Example

From a caller two directories below the repository root, configure the Google provider in the caller and pass the [synthetic development ranges](../../docs/networking.md#address-plan).

```hcl
module "network" {
  source = "../../modules/network"

  project_id            = "example-dev-123456"
  network_name          = "app-dev"
  region                = "us-central1"
  subnet_cidr           = "10.40.0.0/25"
  required_subnet_ips   = 112
  private_services_cidr = "10.41.0.0/16"
}
```

## Prerequisites

- Terraform 1.16.3 or later and `hashicorp/google` 8.12.0 through the 8.x series.
- The bootstrap operator enables `compute.googleapis.com` and `servicenetworking.googleapis.com` in the environment project. Follow the [API ownership matrix](../../docs/networking.md#api-ownership). Grant the network operator only the permissions needed to manage the VPC, subnet, firewall rules, reserved ranges and private connection. Check the Service Networking service agent before use.
- Reserve both ranges in the environment's address inventory. Check existing networks, other allocations, routes, peers, VPNs and planned expansion. Terraform checks only the two supplied ranges. Verify region availability and applicable organization policies separately.

## Inputs

All inputs are required and reject null. There is no shared project, implicit address pool or assumed workload size.

| Input | Type | Contract |
| --- | --- | --- |
| `project_id` | string | 6–30 lowercase letters, digits or hyphens. Start with a letter and end with a letter or digit. |
| `network_name` | string | 1–56 lowercase letters, digits or hyphens. Start with a letter and end with a letter or digit. Leave room for generated resource suffixes. |
| `region` | string | Lowercase single-region syntax such as `us-central1`. Use the same region for the future backend. |
| `subnet_cidr` | string | Aligned RFC 1918 primary IPv4 block of `/26` or larger. |
| `required_subnet_ips` | number | Positive whole number of usable addresses including rollout overlap, retained addresses, other consumers and headroom. |
| `private_services_cidr` | string | Separate aligned RFC 1918 IPv4 block of `/24` or larger. Google [recommends a `/16`](https://docs.cloud.google.com/vpc/docs/configure-private-services-access). |

Both endpoints of each block must be private. The module rejects host bits, noncanonical forms, equal blocks and containment in either direction. Adjacent ranges are valid. It subtracts four reserved addresses from the primary subnet. The example needs 96 addresses for two overlapping revisions plus a 16-address reserve. A `/25` provides 124 usable addresses. Recompute the [rollout budget](../../docs/networking.md#rollout-capacity) before choosing a smaller range.

## Outputs and ordering

| Output | Contract |
| --- | --- |
| `network_id` | VPC resource ID. Pass `module.network.network_id` directly to the future SQL module's private network input. Its explicit dependency orders consumers after the PSA connection. |
| `subnet_id` | Regional subnet resource ID for backend Direct VPC egress. It follows subnet creation independently of PSA. |

The connection references the allocation by name and waits for both egress rules. Its completion is an ordering signal only. Network propagation, routes, IAM and successful database login require separate verification. See [ADR 0007](../../docs/adr/0007-private-network-readiness.md).

## Egress and logging

Use `PRIVATE_RANGES_ONLY` with Direct VPC egress for each backend revision. Apply the `cloud-sql-client` network tag only to authorized connector clients, including any migration runner using this path. Leave the frontend off this subnet.

| Priority | Target | Destination | Action |
| --- | --- | --- | --- |
| 900 | `cloud-sql-client` | PSA allocation | Allow TCP 3307 |
| 1000 | All VPC clients | PSA allocation | Deny all protocols |

These rules cover the entire allocation. They do not select an individual database or grant database access. The [Cloud SQL connector](https://docs.cloud.google.com/sql/docs/postgres/sql-proxy) also needs DNS and outbound HTTPS on TCP 443 to the Cloud SQL Admin API. Keep that path available separately. Review effective firewall policy and tag assignment before deployment. Direct PostgreSQL traffic on TCP 5432 falls under the deny rule.

Private Google Access is enabled on the subnet. VPC Flow Logs use five-minute aggregation, 10% secondary sampling and no optional metadata annotations. Flow records can still contain IP addresses and incur charges. See [ADR 0008](../../docs/adr/0008-private-services-egress.md) for limitations and cost trade-offs.

## Changes and removal

Coordinate subnet changes with consumers. Inventory producer resources before changing the allocation. Changing the reserved range does not migrate existing producer subnets. The connection uses `deletion_policy = "PREVENT"`. Decommission consumers first, verify producer cleanup and obtain a separate review before changing that policy and recording the change in state. Do not remove peering manually to bypass a dependency. See the [provider lifecycle guidance](https://registry.terraform.io/providers/hashicorp/google/8.12.0/docs/resources/service_networking_connection).

## Local verification

Follow the [repository checks](../../AGENTS.md#validation-once-terraform-exists) with `TARGET=modules/network`. The [mocked suite](tests/network.tftest.hcl) uses plans only. After backend-disabled initialization, inspect `terraform -chdir=modules/network graph -type=plan`. The detailed graph includes output dependencies. Follow edges from `output.network_id` to the connection, then to the allocation and both firewall rules, and from each to the VPC. Follow `output.subnet_id` through the subnet to the VPC.

For issue #17, Terraform 1.16.3 with Google 8.12.0 passed 24 runs. All three valid plans contained the six expected resources and 21 rejection cases caught invalid inputs or violated preconditions. An isolated caller using the example also passed a mocked plan. The graph preserved the output dependency across that module boundary. The [Cloud SQL example](../cloud_sql/README.md#local-verification) verifies the path to the SQL instance.

Checkov 3.4.15 reported 35 passing checks for the network module. Three checks cover the firewall relationship, flow logging and Private Google Access. The remaining 32 check unrestricted ingress across the two egress rules. Its ingress checks cannot establish egress behavior. The mocked assertions verify the configured priorities, tags, destination, port and deletion policy. Test real reachability, negative paths and log delivery only in an authorized sandbox.
