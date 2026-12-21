# Phase 3 network and security design

[Issue #16](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/16) defines the design. [Issue #17](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/17) implements the [network module](../modules/network/README.md) with a subnet, private services access and [egress controls](adr/0008-private-services-egress.md). Cloud Run, SQL, IAM and API enablement remain outside this module. All addresses and capacity figures are synthetic. The design follows [ADR 0003](adr/0003-runtime-and-data-path.md) and the [readiness and cost decisions in ADR 0007](adr/0007-private-network-readiness.md).

## Address plan

Each environment owns a custom-mode VPC in its own project. The VPC is global. The backend uses one regional primary subnet for Direct VPC egress. Reserve a separate global internal range for private services access (PSA) on the same VPC. The service producer allocates subnets from it. Never attach Cloud Run to that range.

| Environment | Example region | Backend subnet | PSA allocation |
| --- | --- | --- | --- |
| Development | `us-central1` | `10.40.0.0/25` | `10.41.0.0/16` |
| Staging | `us-central1` | `10.42.0.0/25` | `10.43.0.0/16` |
| Production | `us-central1` | `10.44.0.0/25` | `10.45.0.0/16` |

The development subnet spans `10.40.0.0–10.40.0.127`. Google reserves the [first two and last two primary addresses](https://docs.cloud.google.com/vpc/docs/subnets), leaving `10.40.0.2–10.40.0.125` for allocation. The frontend has no VPC attachment in this design.

### Rollout capacity

[Direct VPC egress](https://docs.cloud.google.com/run/docs/configuring/vpc-direct-vpc) requires a subnet of `/26` or larger. Cloud Run reserves blocks of 16 addresses, uses about two addresses per steady-state service instance and can retain addresses for up to 20 minutes after scale-down. Count draining revisions even after they stop receiving traffic.

For planning, round each revision's estimated demand up to a whole block. This conservative estimate is a sizing assumption. It does not predict the exact allocator behavior.

| Synthetic scenario | Calculation | Addresses |
| --- | --- | ---: |
| One backend revision at 20 instances | `16 × ceil(2 × 20 / 16)` | 48 |
| Old and new revisions overlap | `2 × 48` | 96 |
| Usable space in a `/25` | `128 − 4` | 124 |
| Remaining during rollout | `124 − 96` | 28 |
| Third equally sized revision before release | `3 × 48` | 144 |

For this example, keep one extra 16-address block free for bursts. The two-revision demand plus reserve is 112, leaving 12 additional addresses. A `/26` provides only 60 usable addresses. A third revision exceeds the `/25` even before the reserve. Wait for address release, stagger rollouts or size a larger subnet before deployment.

The future root must include other subnet consumers, migration tasks and rapid rollbacks in its budget. Check regional quotas and [temporary scaling above configured limits](https://docs.cloud.google.com/run/docs/configuring/max-instances). Recalculate [database connections](cost-estimation.md#capacity-and-reliability) separately. Choose actual scaling limits from load tests and the database connection budget.

### Range validation and ownership

1. **Network module.** Accept canonical RFC 1918 IPv4 CIDRs, reject host bits, malformed values and any intersection, including equality or containment in either direction. Compare inclusive start and end addresses. Reject a subnet smaller than `/26` or below the caller's usable-address budget. For example, reject `10.40.0.0/16` as the PSA allocation for the development subnet.
2. **Network operator.** Reserve against the address inventory before any live use. Check all primary and secondary ranges, other PSA allocations, planned networks, peers, VPN and on-premises routes, including dynamic routes. Check the proposed subnet and allocation across environments even while projects remain isolated. Local input validation cannot discover these external conflicts.
3. **Service capacity.** Google recommends a [`/16` allocation with a `/24` minimum](https://docs.cloud.google.com/vpc/docs/configure-private-services-access). A `/16` contains 256 aligned `/24` blocks. Allow at least a free [`/24` for each new Cloud SQL region or database type](https://docs.cloud.google.com/sql/docs/postgres/configure-private-services-access) and budget for other producer services. Check that enough contiguous blocks remain. A custom route matching or contained in the allocation can reduce usable space. A route to `10.41.8.0/24` would exclude that block from the development example.

## API ownership

The bootstrap operator checks billing, organization policy and API availability in each environment project before handing it to the workload deployer. The operator owns [Service Usage enablement](https://docs.cloud.google.com/service-usage/docs/enable-disable), waits for operations to finish and verifies required service identities and permissions. Missing prerequisites stop deployment. Child modules must leave shared APIs enabled when resources are removed.

| Owner and timing | Service names | Consumer |
| --- | --- | --- |
| Bootstrap operator, project preparation | `serviceusage.googleapis.com`, `cloudresourcemanager.googleapis.com`, `iam.googleapis.com` | Service inventory, project policy and service accounts |
| Bootstrap operator, before state and core resources | `storage.googleapis.com`, `artifactregistry.googleapis.com`, `secretmanager.googleapis.com` | State and application storage, image repository, secret containers |
| Bootstrap operator, before the private network | `compute.googleapis.com`, `servicenetworking.googleapis.com` | VPC, subnet, reserved range and PSA connection |
| Bootstrap operator, before SQL and runtime deployment | `sqladmin.googleapis.com`, `run.googleapis.com` | PostgreSQL management, connector API calls and Cloud Run services |
| Identity administrator, when impersonation or federation is used | `iamcredentials.googleapis.com` for impersonation, `sts.googleapis.com` for federation | Short-lived credentials in the relevant identity project |
| Key administrator, only for customer-managed keys | `cloudkms.googleapis.com` | Explicitly selected keys in the key project |

Billing and observability APIs stay with their respective operators under the [bootstrap sequence](architecture.md#environment-and-bootstrap-sequence). Direct VPC egress needs no Serverless VPC Access connector. Keep the Cloud Run service agent's network permissions separate from the application identities.

**Privilege boundary.** The workload deployer may consume approved services and attach only explicitly assigned runtime accounts through [`iam.serviceAccounts.actAs`](https://docs.cloud.google.com/run/docs/configuring/services/service-identity). It must never grant itself permissions. Withhold the following capabilities and have a separate authorized operator manage privileged changes.

- [API enablement and disablement](https://docs.cloud.google.com/service-usage/docs/access-control), including `serviceusage.services.enable` and `serviceusage.services.disable`.
- Project or service account policy administration, including `resourcemanager.projects.setIamPolicy` and `iam.serviceAccounts.setIamPolicy`, custom role escalation, federation trust edits and service account key creation.
- Unrestricted impersonation or token creation, migration identity attachment, billing administration, state bucket administration, direct secret payload access and cross-environment grants.

A deployer that can change runtime code can exercise the runtime's access indirectly. Review deployments accordingly. Keep IAM changes that could elevate the deployer in a separate operator-controlled step, even when the future root describes the desired grants. See [service account security guidance](https://docs.cloud.google.com/iam/docs/best-practices-service-accounts).

## Module dependencies

| Owner | Inputs and obligations | Consumer |
| --- | --- | --- |
| Environment root, Phase 4 | Supply the project, region, reviewed address inventory, CIDRs and capacity budget. Coordinate privileged prerequisites and separate accounts. | All modules in the same environment |
| [Network #17](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/17) | The network module owns the VPC, subnet, PSA allocation, two egress rules and Service Networking connection. The `network_id` output depends on the connection. | The root passes `network_id` directly to SQL and both identifiers to backend egress. |
| [Cloud SQL #18](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/18) | Consume the dependency-bearing network ID as the private network. Disable public IPv4 and enable IAM database authentication. | Backend and migration runner use the instance connection name and database name. |
| [Cloud Run #19](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/19) | Accept a service role, dedicated identity, digest, scale limits and role-specific settings. Return service name and canonical URL. | The frontend uses the backend URL. The IAM owner uses the backend service name. |
| [Identities and grants #20](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/20) | Define approved bindings and denied actions for the root and privileged operator. Create identities before attaching them. | Bind the frontend account after backend creation. Verify access before routing traffic. |

The root supplies Phase 2 outputs to the appropriate callers. The publisher uses `repository_uri` and returns a verified digest. Scope backend object grants to `bucket_name` and secret grants to selected `secret_ids`. A separate writer supplies the pinned secret versions. Keep the log destination, image retention and key decisions with their [Phase 2 owners](phase-2-review.md#handoff-to-phase-3).

## Invocation and database access

- **Browser to frontend.** Both services start authenticated. Only the frontend may explicitly opt into anonymous invocation after review. Keep the backend invoker check enabled. Reject backend public access requests and broad grants to `allUsers` or `allAuthenticatedUsers`.
- **Frontend to backend.** Grant only the frontend runtime `roles/run.invoker` on the backend for application calls. The managed HTTPS endpoint remains network-reachable. The server proxy must allowlist routes, discard caller-supplied service credentials and acquire a [Google ID token](https://docs.cloud.google.com/run/docs/authenticating/service-to-service) with the backend service URL as audience. Use `X-Serverless-Authorization` for that token when preserving user authorization. FastAPI must authorize the user separately.
- **Backend to PostgreSQL.** Use Direct VPC egress with `PRIVATE_RANGES_ONLY` in the subnet's region. Attach the `cloud-sql-client` network tag to each authorized backend revision and migration runner using this path. The VPC denies other egress to the PSA block. Configure the [language connector](https://docs.cloud.google.com/sql/docs/postgres/language-connectors) for private IP, encrypted connections and automatic IAM authentication. Provide DNS, outbound HTTPS on TCP 443 to `sqladmin.googleapis.com` and [TCP 3307 to the private instance address](https://docs.cloud.google.com/sql/docs/postgres/sql-proxy). Scope VPC rules to the database path. Allowing only native PostgreSQL TCP 5432 would break the connector. Use startup retries and bounded pools.
- **Database identities.** Enable [`cloudsql.iam_authentication`](https://docs.cloud.google.com/sql/docs/postgres/create-edit-iam-instances). Use separate backend and migration service accounts with matching IAM database users, `roles/cloudsql.client` and `roles/cloudsql.instanceUser` at the narrowest supported scope. The connector runs as the principal logging in. [Database grants](https://docs.cloud.google.com/sql/docs/postgres/iam-logins) are separate. Grant the backend required application data operations only. Reserve schema changes for a controlled migration runner with its own private path and identity. Neither the frontend nor the backend can impersonate that runner.

## Verification and limits

In Phase 3, use mocked plans to reject overlapping ranges, inadequate capacity, public SQL IPv4, unsafe production deletion, anonymous backend access and excessive grants. Inspect the dependency graph for the PSA prerequisite. A successful mocked plan cannot establish connectivity or effective IAM.

In authorized Phases 4 and 7, verify API readiness, actual routes, address consumption during rollout, connector startup and reconnection, valid and invalid token audiences, denial of backend schema changes, migration access and recovery. Capture sanitized results for [the Phase 3 handoff](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/21).
