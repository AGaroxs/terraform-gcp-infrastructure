# IAM contract fixture

This test-only Terraform configuration models the [access matrix](../../docs/iam.md) using synthetic resource identifiers. It has no backend configuration, provider configuration or outputs. Never deploy it or use it as an environment root. The [suite](tests/grants.tftest.hcl) mocks Google for plan-only runs. No credentials, APIs or live resources are required. Future operators must satisfy the [API prerequisites](../../docs/networking.md#api-ownership).

## Inputs

- `accounts` is a required object of five distinct service account email strings in the example project. The deployer participates in the separation check and receives no fixture grants.
- `backend_invoker` is a required IAM member string matching the frontend account exactly.
- `object_roles` is a set of strings limited to `roles/storage.objectViewer` and `roles/storage.objectCreator`.
- `secret_versions` maps unversioned secret resource IDs to numeric versions. This fixture approves only `app_token` version 3. Both optional collections default to empty, including for null inputs.

The following synthetic test inputs request read access to objects and one secret version.

```hcl
variables {
  accounts = {
    frontend  = "web-dev@example-dev-123456.iam.gserviceaccount.com"
    backend   = "api-dev@example-dev-123456.iam.gserviceaccount.com"
    migration = "migrate-dev@example-dev-123456.iam.gserviceaccount.com"
    publisher = "publish-dev@example-dev-123456.iam.gserviceaccount.com"
    deployer  = "deploy-dev@example-dev-123456.iam.gserviceaccount.com"
  }
  backend_invoker = "serviceAccount:web-dev@example-dev-123456.iam.gserviceaccount.com"
  object_roles    = ["roles/storage.objectViewer"]
  secret_versions = { "projects/example-dev-123456/secrets/app_token" = 3 }
}
```

## Local verification

Follow [repository validation](../../AGENTS.md#validation-once-terraform-exists) with `TARGET=tests/iam`. The two valid plans contain eight and eleven resources respectively. Both include one repository writer, one backend invoker, four conditional SQL memberships and two IAM database users. The second adds two bucket grants and one conditional secret grant. Seventeen rejection cases exercise identity reuse across all three workload account pairs, broad invocation, excessive roles and unauthorized secrets.

Checkov 3.4.15 reported seven passing checks on the repository, bucket and project member declarations. It did not directly cover the v2 invoker, secret member or SQL users. Terraform assertions inspect their planned values. Neither tool evaluates effective IAM, condition execution, PostgreSQL grants or inherited access. Account creation, deployment privileges, service agents, trust, state and billing are documented boundaries outside these plans.
