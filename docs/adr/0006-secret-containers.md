# 0006. Separate secret containers from version management

**Accepted for the Secret Manager module · Phase 2**

## Context

Terraform needs stable secret references across environments. Payloads in configuration or data sources could persist in state or plans. Placement decisions affect residency and recurring costs.

## Decision

Key containers by secret name. Return only unversioned resource IDs. Keep the external writer, runtime reader and Terraform identity separate. Default to automatic replication and allow an explicit set of regions per module call. Require Terraform deletion protection.

## Alternatives and consequences

Managing versions inside Terraform would expand access to sensitive data. Splitting ownership requires the release process to verify that a pinned version exists before starting a consumer. Explicit replicas incur per-location charges. Changing placement requires migrating to a new container. Direct API deletion remains subject to IAM.

## Verification

Review mocked plans for metadata-only resources and both replication modes. Require Checkov deletion protection coverage. In a future authorized environment, verify that the deployer cannot read versions and that rotation and rollback work independently of Terraform.
