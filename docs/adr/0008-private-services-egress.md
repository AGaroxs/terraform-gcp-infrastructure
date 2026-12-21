# 0008. Restrict egress to the private services allocation

**Accepted for the network module · Phase 3 · [Issue #17](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/17)**

## Context

[ADR 0003](0003-runtime-and-data-path.md) requires the backend and the separate migration identity to connect to PostgreSQL through a private-IP Cloud SQL connector. The subnet alone does not restrict outbound traffic. The initial VPC lacked explicit firewall rules, which Checkov flagged under `CKV2_GCP_18`. The network must exist before SQL assigns a private address.

## Decision

Restrict egress to the reserved PSA block. Deny all protocols at priority 1000 and allow only TCP 3307 at priority 900 for clients tagged `cloud-sql-client`. Both rules precede the Service Networking connection. The [network output dependency](0007-private-network-readiness.md) therefore covers these rules as well.

The future backend and migration runner must use the tag on authorized clients. Limit who can assign tags or deploy revisions. A network tag selects traffic. Authentication still requires the correct IAM identity and PostgreSQL grants. Keep DNS and HTTPS access to Google APIs independent of the PSA data path.

Enable Private Google Access and sampled subnet flow logs. Use five-minute aggregation, a 0.1 secondary sampling rate and no optional metadata annotations to limit log volume.

## Consequences and alternatives

- A single allow rule would leave implied egress available to other clients. A network-wide deny to all destinations would also disrupt unrelated traffic. The selected rules affect only the PSA block and add no ingress exceptions.
- The exception covers every address in the allocation on the connector port. A rule using the instance IP would introduce a reverse dependency on SQL. Revisit the scope before adding other producer services or direct database clients.
- [Cloud Run network tags](https://docs.cloud.google.com/run/docs/configuring/vpc-direct-vpc) are revision-specific. Ensure every intended revision carries the tag. Review [effective firewall rules](https://docs.cloud.google.com/firewall/docs/firewalls), including higher-priority rules and organization policies.
- [VPC Flow Logs](https://docs.cloud.google.com/vpc/docs/flow-logs) generate billable telemetry. Secondary sampling follows Google's primary sampling. Logs can miss connections and do not identify the Cloud Run revision. Restrict readers and review retention and ingestion costs.

## Verification

Inspect the Terraform graph and mock both rules in the [network suite](../../modules/network/tests/network.tftest.hcl). In an authorized environment, confirm tagged connector access, rejection of untagged and direct PostgreSQL connections, required API access and expected flow records. No live traffic was tested for this decision.
