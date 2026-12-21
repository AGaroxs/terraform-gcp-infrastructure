# Secret Manager containers

Create one protected global Secret Manager container per name, with one replication policy per module call. Terraform manages metadata only. Values, version creation, rotation, IAM and provider configuration stay outside this module. See [ADR 0006](../../docs/adr/0006-secret-containers.md).

## Example

From a future environment root with a configured Google provider, supply synthetic identifiers only.

```hcl
module "app_secrets" {
  source = "../../modules/secret_manager"

  project_id        = "example-dev-123456"
  secret_names      = ["service-token", "webhook_key"]
  replication_mode  = "user_managed"
  replica_locations = ["us-central1", "us-east1"]
}
```

Omit both replication inputs for automatic placement. For different placement policies, use separate module calls with disjoint names.

| Input | Type | Contract |
| --- | --- | --- |
| `project_id` | string | Required, non-null project ID of 6–30 lowercase letters, digits or hyphens. Start with a letter and end with a letter or digit. |
| `secret_names` | list(string) | Required, non-null, nonempty list of distinct [secret IDs](https://cloud.google.com/secret-manager/docs/reference/rest/v1/projects.secrets/create). Use 1–255 ASCII letters, digits, underscores or hyphens. Ensure project-wide uniqueness. Names are visible in state. |
| `replication_mode` | string | Omitted or null selects `automatic`. The other choice is `user_managed`. |
| `replica_locations` | list(string) | Omitted or null selects an empty list. Automatic placement requires an empty list. User-managed placement requires distinct lowercase regions, at least one. Validate availability and organization policy separately. |

The sole output `secret_ids` maps names to unversioned resource IDs such as `projects/example-dev-123456/secrets/service-token`. The IDs are stable when the input list is reordered.

## Caller responsibilities

1. Enable `secretmanager.googleapis.com`. Use Terraform 1.16.3 or later with the Google 8.x provider from 8.12.0. Grant the provisioning identity secret metadata creation at project scope and read/update permissions as needed. Keep version access and IAM administration separate.
2. An authorized external writer with `roles/secretmanager.secretVersionAdder` on the target secret adds versions through a secure process. Keep the contents out of Terraform, logs and Git. A new container has no usable version.
3. Grant the consuming identity `roles/secretmanager.secretAccessor` only on required secrets. Pin a numeric version outside this module. Rotate by adding a new version, verifying the new deployment and retiring the previous version after the rollback window under a separate authorized identity.
4. Review [replication costs and placement](https://cloud.google.com/secret-manager/docs/choosing-replication) before creation. Automatic replication counts as one billing location. User-managed replication counts each selected location. It still uses a global secret resource.

## Replacement and deletion

Replication placement is immutable. For a change, create a differently named container, populate it externally and migrate consumers before retiring the old one. Terraform deletion protection blocks removal and replacement, including removal of a name from the list. Decommissioning requires a separate reviewed change to disable protection in state and authorize deletion. Deleting a secret removes all its versions. Terraform protection cannot prevent direct API deletion.

## Verification

Follow the [repository checks](../../AGENTS.md#validation-once-terraform-exists) with `TARGET=modules/secret_manager`. Inspect the two successful mocked plans for exactly two `google_secret_manager_secret` resources each and the single ID map. The other runs must reject invalid inputs. Checkov policy `CKV2_LOCAL_1` checks deletion protection. Live placement, permissions and rotation remain untested.
