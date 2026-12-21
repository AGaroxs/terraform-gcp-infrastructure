# Artifact Registry module

Creates a private, single-region Docker repository in Google Cloud Artifact Registry (`STANDARD_REPOSITORY`) with retention safeguards and dry-run cleanup enabled by default.

## Scope

This module creates only the `google_artifact_registry_repository` resource. It does **not** configure providers, backends, IAM bindings, container builds or vulnerability scanning resources. The module grants no access. Review inherited permissions and repository bindings before assuming that access is private.

## API prerequisites

Use Terraform 1.16.3 or later with `hashicorp/google` from 8.12.0 through the 8.x series. Enable the following APIs before deployment:

- `artifactregistry.googleapis.com`
- `cloudkms.googleapis.com` (only when `kms_key_name` is set)

## Caller permissions and responsibilities

- **Terraform deployer**: Needs permission to create, read, update and delete the target repository (and IAM grants managed in the calling root).
- **Image publisher identity**: Grant `roles/artifactregistry.writer` scoped to the repository resource outside this module.
- **Cloud Run service agent**: Grant repository reader access only when required for cross-project or restricted image pulls. Never bind `allUsers` or `allAuthenticatedUsers`.
- **CMEK (optional)**: When providing `kms_key_name`, grant the Artifact Registry service agent encrypt/decrypt permission on the referenced CryptoKey before creating the repository.

## Deletion and retention behavior

- Destroying the repository permanently deletes all stored container images and tags in it. Protect production repositories with change review in the environment root.
- `cleanup_policy.dry_run` defaults to `true`, so Artifact Registry logs candidate deletions in Cloud Audit Logs without removing images. Review dry-run logs before setting `dry_run = false`.
- `keep-recent-versions` retains the newest versions per package (default `10`, minimum `2`). An older deployed or rollback digest can fall outside this window. Tag those digests with a configured protected prefix, retain the tags and verify the [cleanup preview](https://cloud.google.com/artifact-registry/docs/repositories/cleanup-policy) before enabling deletion.
- `delete-old-untagged` deletes untagged digests older than `untagged_older_than_days` (`30` days by default).
- Deletion of tagged images is disabled by default (`tagged_older_than_days = null`). When enabled, `tagged_older_than_days` must be greater than or equal to `untagged_older_than_days`.
- When `protected_tag_prefixes` is non-empty, `keep-protected-tags` retains matching tagged images indefinitely. In Artifact Registry, `KEEP` policies take precedence over `DELETE` policies.

## Inputs

| Name | Type | Default | Constraints and notes |
| --- | --- | --- | --- |
| `project_id` | `string` | required | Non-null GCP project ID matching `^[a-z][a-z0-9-]{4,28}[a-z0-9]$`. |
| `location` | `string` | required | Non-null single GCP region (for example, `us-central1`). Multi-regions are rejected. |
| `repository_id` | `string` | required | Non-null repository ID (1-63 chars, lowercase letters, digits and hyphens). |
| `description` | `string` | `"Private Docker image repository managed by Terraform."` | Non-empty, non-null, up to 256 characters. |
| `labels` | `map(string)` | `{}` | Non-null GCP resource labels. Keys match `^[a-z][a-z0-9_-]{0,62}$`; values match `^[a-z0-9_-]{0,63}$`. |
| `kms_key_name` | `string` | `null` | Nullable. When `null`, uses Google-managed encryption. Otherwise must match a Cloud KMS CryptoKey resource name. |
| `cleanup_policy` | `object` | `{}` | Non-null object with optional `dry_run` (`bool`, default `true`), `keep_recent_count` (integer `2-100`, default `10`), `untagged_older_than_days` (integer `1-3650`, default `30`), `tagged_older_than_days` (nullable integer `>= untagged_older_than_days` and `<= 3650`, default `null`), and `protected_tag_prefixes` (list of unique strings matching `^[A-Za-z0-9_.-]{1,128}$`, default `[]`). |

## Outputs

| Name | Description |
| --- | --- |
| `repository_uri` | Canonical Docker repository URI (`<location>-docker.pkg.dev/<project>/<repository_id>`) for publishing and referencing images by digest. |

## Verification

Follow the [repository checks](../../AGENTS.md#validation-once-terraform-exists) with `TARGET=modules/artifact_registry`. The mocked tests cover both default encryption and an explicit key reference. A passing `CKV_GCP_84` check alone cannot establish that a customer-managed key was selected. See the [Phase 2 review](../../docs/phase-2-review.md#checkov-findings-and-limits).

## Example

```hcl
module "app_images" {
  source = "../../modules/artifact_registry"

  project_id    = "example-dev-123456"
  location      = "us-central1"
  repository_id = "app-images"

  labels = {
    environment = "development"
    managed_by  = "terraform"
  }

  cleanup_policy = {
    dry_run                  = true
    keep_recent_count        = 10
    untagged_older_than_days = 30
    tagged_older_than_days   = null
    protected_tag_prefixes   = ["release-", "rollback-"]
  }
}
```
