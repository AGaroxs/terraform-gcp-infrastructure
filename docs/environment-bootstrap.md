# Environment isolation and GCS bootstrap runbook

[Issue #28](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/28) · [Environment isolation](adr/0001-environment-isolation.md) · [External state ownership](adr/0002-state-bootstrap.md)

**Design and offline rehearsal only.** The three roots are planned. No bucket, account, backend or alert has been configured by this work. This guide grants no authorization. For local validation keep the backend disabled, use mocked providers and never supply operational settings.

## Synthetic inventory

Select the environment by its reviewed root directory under `environments/`. Use the following fictional inventory only for comparison. Real project IDs and numbers, confirmed bucket ownership, principal emails, contacts and approvals belong in a protected operations inventory outside Git. Never probe the example names for availability.

| Root | Project ID | Region | Backend subnet | Private services allocation | Budget owner |
| --- | --- | --- | --- | --- | --- |
| development | `example-dev-123456` | `us-central1` | `10.40.0.0/25` | `10.41.0.0/16` | dev-budget@example.invalid |
| staging | `example-stg-123456` | `us-central1` | `10.42.0.0/25` | `10.43.0.0/16` | stg-budget@example.invalid |
| production | `example-prod-123456` | `us-central1` | `10.44.0.0/25` | `10.45.0.0/16` | prod-budget@example.invalid |

The common region follows the [address plan](networking.md#address-plan). Each project owns a separate VPC. Validate all six ranges against one another and check actual routes, peers, reservations and rollout headroom before use.

| Root | Terraform state | Application objects | Application access logs |
| --- | --- | --- | --- |
| development | `example-dev-state-123456` | `example-dev-app-objects` | `example-dev-logs-123456` |
| staging | `example-stg-state-123456` | `example-stg-app-objects` | `example-stg-logs-123456` |
| production | `example-prod-state-123456` | `example-prod-app-objects` | `example-prod-logs-123456` |

The bootstrap operator owns the state bucket outside the application lifecycle. The [storage module](../modules/storage/README.md) owns only application objects. Its caller supplies the existing private access-log bucket and arranges delivery under [ADR 0005](adr/0005-application-storage.md). Never grant application or log delivery identities access to state.

| Root | Deployer | Frontend | Backend | Migration | Image publisher |
| --- | --- | --- | --- | --- | --- |
| development | `deploy-dev` | `web-dev` | `api-dev` | `migrate-dev` | `publish-dev` |
| staging | `deploy-stg` | `web-stg` | `api-stg` | `migrate-stg` | `publish-stg` |
| production | `deploy-prod` | `web-prod` | `api-prod` | `migrate-prod` | `publish-prod` |

Each account ID expands to `ACCOUNT_ID@PROJECT_ID.iam.gserviceaccount.com` using its own row. For example, development uses `deploy-dev@example-dev-123456.iam.gserviceaccount.com` for both state and resource operations. Verify the two authentication paths separately. Reject any repeated project, bucket or full account email independently, including reuse across purposes. Never select a project from a workspace or read another root's state. Promote reviewed code and image digests only.

## Authorization gate

Stop before any cloud access unless approval explicitly identifies the environment, operator, permitted actions, time window and recovery owner. Record the following evidence before workload deployment. Missing prerequisites require a separate authorized bootstrap step.

- **Platform owner** confirms the dedicated project ID and number, billing ownership, region, quotas, organizational restrictions, network inventory and cleanup plan. Check all [API prerequisites](networking.md#api-ownership), including Service Usage, Resource Manager, IAM, Storage and IAM Credentials for impersonation. Verify required service agents. Keep API administration outside the deployer.
- **Budget owner** approves the [monthly and peak estimate](cost-estimation.md), including SQL, storage versions, soft deletion and logging. Record currency, limit, billing contact and escalation contact. Confirm a project-scoped budget and delivery to verified recipients using the [initial alert thresholds](cost-estimation.md#alerts-and-response). [Budget alerts](https://docs.cloud.google.com/billing/docs/how-to/budgets) can arrive late and do not cap spending.
- **Identity administrator** approves the [access matrix](iam.md#access-matrix), checks inherited access and creates separate accounts. Keep project IAM, account delegation, migration attachment, billing and trust changes outside routine deployments. Use [keyless ADC impersonation](https://docs.cloud.google.com/docs/terraform/authentication) from an approved individual identity with MFA. Limit Token Creator to the selected account and authorized period. Never use service account keys.

## Operator preparation

1. Create the dedicated state bucket before backend initialization. Independently verify its owning project number, approved location, uniform bucket-level access, public access prevention and Google-managed encryption. Protect it from deletion by workload identities.
2. Enable [Object Versioning](https://docs.cloud.google.com/storage/docs/object-versioning). Agree on a recovery window and review [soft deletion](https://docs.cloud.google.com/storage/docs/soft-delete), noncurrent generation cleanup and costs. Never expire live state or active locks. Avoid retention policies or holds that prevent normal lock removal.
3. Grant the environment deployer [Storage Object Admin](https://docs.cloud.google.com/storage/docs/access-control/iam-roles) only on its own state bucket for backend operations. This role can delete objects. Restrict impersonation, audit writes and reserve restore approval and bucket administration for operators. Review inherited grants and remove temporary bootstrap access after verification.
4. Record the approved target and reviewer outside Git. A second operator checks the inventory against the bucket metadata and effective access. A familiar bucket name alone cannot establish ownership.

## First initialization checklist

Future roots declare the [partial backend](https://developer.hashicorp.com/terraform/language/backend) in `backend.tf`. This illustrative block does not create a bucket.

```hcl
terraform {
  backend "gcs" {}
}
```

Supply only top-level backend arguments in an ignored file such as `environments/development/development.tfbackend`. This offline example shows the expected shape.

```hcl
bucket = "example-dev-state-123456"
prefix = "application"
```

Use the default workspace only. With the [GCS backend](https://developer.hashicorp.com/terraform/language/backend/gcs), the expected state object is `application/default.tfstate` in that environment's bucket. The prefix is identical across buckets. Keep credentials out of backend files, arguments and plans. Terraform caches backend configuration locally and in saved plans. Never transfer these between roots.

| Independent check | Required match before initialization |
| --- | --- |
| Working directory | Clean checkout of the approved root and revision. Check for local state, backups, cached backend metadata, workspace overrides and inherited CLI arguments. Stop on unexpected files or settings. |
| Backend | Trace ADC and any backend impersonation or credential overrides to the approved deployer. Verify the selected file, owning project number, bucket, prefix and default workspace. Have the authorized operator check for current and historical state and outstanding locks. |
| Provider | Independently trace ADC, provider impersonation and aliases. Compare the effective account, explicit project and region with the same row. A provider project setting cannot redirect the backend. |
| Decision | Proceed only for an approved fresh target with all checks satisfied. If either principal is uncertain, access is denied, or state or a lock already exists, stop. Never treat an unreadable destination as empty. |

Only after these checks may an authorized operator supply the reviewed file via `-backend-config=PATH` during initialization in the selected root. Start new state directly on GCS. Confirm the workspace and destination again before any write. Do not accept migration prompts. An established environment needs a separate review of its known state history before resuming normal operations.

## Offline mismatch rehearsal

1. Select `environments/development`. The synthetic provider project and account are `example-dev-123456` and `deploy-dev@example-dev-123456.iam.gserviceaccount.com`.
2. Simulate a copied file with `bucket = "example-stg-state-123456"` and `prefix = "application"`. The prefix, workspace and provider pass. The bucket belongs to the staging row.
3. **Stop before initialization.** Record the mismatched field, discard the copied configuration and select the development row again. Never borrow staging credentials or grant the development deployer access to staging.
4. Repeat with `example-dev-state-123456`. The inventory now matches. Substituting `deploy-stg` for the backend account must still fail even if the provider is correct. A matching offline comparison proves neither ownership nor live access.

## Lock, recovery and migration decisions

| Event | Operator response |
| --- | --- |
| Another writer holds the lock | Serialize writers per environment. Identify the owning operation, wait for completion and verify normal release. Never disable locking or delete a lock object manually. |
| Automatic unlock failed | Pause retries and confirm no writer remains. Escalate to the recovery operator. Only the original holder should consider [force unlock](https://developer.hashicorp.com/terraform/language/state/locking) for its own failed release with the exact lock ID and approval. If ownership is uncertain, keep writes frozen. |
| Unexpected local or remote state | Stop the fresh setup. Preserve both histories under restricted access. Compare source and destination, generation, lineage, serial and last successful change. Require a separate migration decision, verified backup, rollback plan and authorization. Never silently replace state or merge environments. |
| Suspected corruption or deletion | Freeze all writers. Preserve the current generation if present and inspect version history. The recovery operator selects a known-good generation with matching lineage and reviewed serial, obtains approval and restores it as a new live generation. Recheck the target and reconcile with actual resources under read-only authorization before resuming. State recovery does not restore application data. |

[Issue #35](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/35) tracks the separately authorized sandbox rehearsal. Demonstrate contention, clean release, older-generation recovery, denied bucket deletion and denied cross-environment reads and writes with positive controls. Record recovery time, sanitized outcomes and reviewer sign-off. Keep state contents, credentials and plans out of evidence. Live readiness remains pending.
