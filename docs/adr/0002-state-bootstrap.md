# 0002. Bootstrap remote state outside the application lifecycle

**Accepted for design · Phase 1**

## Context

The GCS backend requires an existing bucket before Terraform can initialize a root. Application maintainers should be able to update resources without administering the bucket that protects their state.

## Decision

Use an operator-managed bootstrap per environment. This is a future operational contract. No backend or bucket exists in this repository.

1. A project administrator confirms the dedicated project, region, budget contact, approved APIs and a time-limited bootstrap identity. Record target metadata in a protected operations inventory outside Git.
2. The operator creates a globally unique dedicated bucket with uniform bucket-level access, public access prevention, object versioning, Google-managed encryption and a reviewed policy for noncurrent versions and soft deletion. Protect the bucket against removal by workload principals. Ensure lifecycle rules never expire live state or locks. Avoid retention rules that block lock release.
3. Grant the environment Terraform identity object access on this bucket only. Start with the backend's documented bucket-level `roles/storage.objectAdmin` grant. Reserve bucket administration and recovery for operators. Assess a narrower custom role only after testing the complete locking cycle.
4. Future roots declare a partial `gcs` backend. Supply `bucket` and `prefix` through an ignored `.tfbackend` file, never credentials. Use `application` as the stable prefix and the default workspace. Check the caller, intended project, bucket owner, prefix and any existing state before initializing a clean working directory. Stop on mismatch.
5. Use ADC for both backend and provider access. Backend authentication runs before provider configuration. A fresh root starts on GCS directly. If existing local state is discovered, stop and separately review a migration, backup, lineage, serial and destination. Never silently overwrite remote state.

## Failure and recovery

- Serialize writers per environment and retain GCS state locking. If a lock persists, identify the owner and confirm no operation is active before escalating to the recovery operator. Never bypass locking to unblock CI.
- Freeze writers after suspected corruption. Preserve the current generation, inspect history with restricted access and check lineage and serial against the last successful change. Restore a reviewed prior generation under change control. Compare against actual resources with an authorized read-only review before resuming writes.
- Test recovery in a disposable environment with a recorded recovery time. A state snapshot contains sensitive metadata. It does not back up database rows or bucket objects.

## Alternatives and consequences

Local bootstrap state would introduce a migration and a sensitive local file. A dedicated automated bootstrap stack adds its own state and privileges. Manual bootstrap is small enough for three roots but can drift. Record and independently verify each bucket setting and IAM binding. Revisit automation if the number of environments grows.

## Verification

Before handoff, test same-environment locking, denial of cross-environment reads, denied bucket deletion by the deployer and recovery from an older object generation. Inspect retention and permissions after any bootstrap change.

References include the [GCS backend contract](https://developer.hashicorp.com/terraform/language/backend/gcs), [partial configuration](https://developer.hashicorp.com/terraform/language/backend#partial-configuration) and [public access prevention](https://cloud.google.com/storage/docs/public-access-prevention).
