# 0007. Make private services access a dependency of the network output

**Accepted for design · Phase 3 · [Issue #16](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/16)**

## Context

[ADR 0003](0003-runtime-and-data-path.md) selects private Cloud SQL connectivity and Direct VPC egress. A VPC can exist before Service Networking finishes connecting the producer network. The [Google provider's private IP example](https://raw.githubusercontent.com/hashicorp/terraform-provider-google/v8.12.0/website/docs/r/sql_database_instance.html.markdown) requires an explicit dependency because Cloud SQL consumes a network reference, while the connection is a separate resource.

## Decision

The future `network` module owns the private services access (PSA) range and connection. Its `network_id` output returns the VPC resource ID with an explicit [output dependency](https://developer.hashicorp.com/terraform/language/block/output#depends_on) on the `google_service_networking_connection` resource. Its `subnet_id` output identifies the regional Cloud Run subnet.

The environment root passes `module.network.network_id` directly to the SQL module's `private_network` input. The SQL instance uses that input in its IP configuration. Reconstructing the ID from a name or looking it up independently would bypass the dependency. The backend also consumes the two network outputs for Direct VPC egress.

The completed connection establishes Terraform ordering. API propagation, routing, database authorization and application readiness require separate checks. An operator enables the APIs and owns privileged grants outside the workload deployment identity, as specified in the [Phase 3 design](../networking.md#api-ownership).

## Alternatives and consequences

- A Boolean flag supplied by the caller cannot establish the actual dependency. A root-wide dependency on the whole network module would couple SQL to unrelated future changes. The output keeps the ordering requirement with its owner. Backend consumers of that ID also wait for PSA.
- Keep the IAM-protected backend endpoint from ADR 0003. Internal-only ingress would change the frontend route and requires a separate reachability review. The chosen design depends on correct invoker grants, token validation and application authorization.
- Keep Direct VPC egress for private ranges. This avoids operating a separate Serverless VPC Access connector. Budget subnet capacity during rollouts and account for network transfer and Cloud SQL instance, storage and backup costs even when web traffic is low. Reuse the [cost worksheet](../cost-estimation.md) before enabling billable services.
- Traffic to public destinations normally bypasses VPC firewall controls with private-range routing. If full egress inspection becomes mandatory, reassess all-traffic routing, Google API access, internet egress through Cloud NAT where needed, and associated charges before changing the design.

## Verification

In issues #17 and #18, verify the output dependency and SQL input path with an isolated test composition. Inspect the dependency graph and ensure the connection precedes the SQL instance. Mocked tests should reject public IPv4 and invalid ranges. In a future authorized environment, test a fresh rollout, private connector access and denied invocation from an untrusted identity. No live controls were tested for this decision.
