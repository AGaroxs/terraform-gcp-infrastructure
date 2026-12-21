# Private application storage

This child module manages a single regional Standard bucket for application objects. It enforces uniform bucket-level access and public access prevention. It creates no IAM bindings, state backend or log destination. See [ADR 0005](../../docs/adr/0005-application-storage.md).

## Example

From a future environment root, with the Google provider configured by the caller, use synthetic inputs like these.

```hcl
module "assets" {
  source = "../../modules/storage"

  project_id             = "example-dev-123456"
  location               = "us-central1"
  bucket_name            = "example-dev-assets-123456"
  access_log_bucket_name = "example-dev-logs-123456"
}
```

## Caller responsibilities

- Enable `storage.googleapis.com`. Use Terraform 1.16.3 or later and `hashicorp/google` from 8.12.0 through the 8.x series.
- Choose a globally unique bucket name without personal or sensitive identifiers. Verify availability, [reserved spellings](https://cloud.google.com/storage/docs/buckets) and regional support with Google Cloud before deployment. Local checks only validate syntax and common reserved patterns.
- The deployer needs `storage.buckets.create` on the project and `storage.buckets.get`, `storage.buckets.update` and `storage.buckets.delete` for the managed bucket as operations require. Grant the runtime only the object operations it needs on this bucket. Review inherited access separately.
- Supply an existing private log bucket in the same environment with restricted readers and a reviewed lifecycle. Grant `group:cloud-storage-analytics@google.com` the `roles/storage.objectCreator` role there as described in [Cloud Storage access logs](https://cloud.google.com/storage/docs/access-logs). Verify log delivery under the application bucket name prefix. Never send logs to state storage.

## Inputs and output

| Input | Type | Contract |
| --- | --- | --- |
| `project_id` | string | Required project ID, 6–30 lowercase letters, digits or hyphens. Start with a letter and end with a letter or digit. |
| `location` | string | Required lowercase single region such as `us-central1`. Converted to uppercase for the bucket. |
| `bucket_name` | string | Required bare name. Use 3–63 lowercase letters, digits and internal hyphens. Avoid the `goog` prefix and Google lookalikes. |
| `access_log_bucket_name` | string | Required distinct bare name with the same syntax. |
| `noncurrent_retention_days` | number | Whole days from 1 to 3650. Omitted or null selects 30. |

Required inputs reject null. The only output is `bucket_name`, the application bucket's bare name.

## Retention and deletion

Versioning preserves overwritten or deleted generations. The [lifecycle rule](https://cloud.google.com/storage/docs/lifecycle) targets archived versions only, measured from when each became noncurrent. It never expires live objects. Deletion is asynchronous. Soft deletion retains deleted versions for seven additional days. Reducing the interval can make existing versions eligible immediately.

Storage and operation charges include retained versions, soft-deleted data and access logs. Estimate overwrite volume and log retention before choosing an interval. This cleanup policy provides no compliance retention lock.

`force_destroy` is fixed to false. Terraform will not empty a bucket during removal. Review remaining versions and backups before deleting or replacing a bucket, including when changing its name or region.

## Verification

Use [the repository checks](../../AGENTS.md#validation-once-terraform-exists) with `TARGET=modules/storage`. The tests mock Google and run plans only. They cannot confirm name availability, effective IAM, log delivery or actual deletion timing.
