# Cloud Run service

Use one instance of this child module for each service. It manages a single [Cloud Run v2 service](https://raw.githubusercontent.com/hashicorp/terraform-provider-google/v8.12.0/website/docs/r/cloud_run_v2_service.html.markdown) with Terraform deletion protection. The caller owns the provider, IAM, release inputs and approvals.

## Example

These calls assume repository-relative paths and existing [registry](../artifact_registry/README.md), [network](../network/README.md) and [secrets](../secret_manager/README.md) modules. The accounts, digests and version are synthetic. A publisher must push and verify the actual images and a separate writer must populate the secret before deployment.

```hcl
module "frontend" {
  source          = "./modules/cloud_run"
  project_id      = "example-dev-123456"
  region          = "us-central1"
  service_name    = "web"
  service_role    = "frontend"
  service_account = "web-dev@example-dev-123456.iam.gserviceaccount.com"
  image           = "${module.registry.repository_uri}/web@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
}

module "backend" {
  source          = "./modules/cloud_run"
  project_id      = "example-dev-123456"
  region          = "us-central1"
  service_name    = "api"
  service_role    = "backend"
  service_account = "api-dev@example-dev-123456.iam.gserviceaccount.com"
  image           = "${module.registry.repository_uri}/api@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
  network = {
    network_id = module.network.network_id
    subnet_id  = module.network.subnet_id
  }
  secret_env = {
    APP_TOKEN = { secret_id = module.secrets.secret_ids["app_token"], version = 3 }
  }
}
```

## Inputs and outputs

Required strings reject null. Optional non-null inputs and omitted scaling fields use their defaults.

| Input | Contract |
| --- | --- |
| `project_id`, `region` | Workload project ID and single region shared by images and the backend subnet |
| `service_name` | Unique within the project and region. Use 1–49 lowercase letters, digits and internal hyphens, starting with a letter. |
| `service_role` | `frontend` or `backend`. The root must bind the correct role to each reviewed image. |
| `service_account` | Dedicated same-project service account email. Assign different identities to the two services. |
| `image` | Regional `repository_uri` followed by a single lowercase image name and `@sha256:` with 64 lowercase hexadecimal digits. Tags and nested paths are unsupported. |
| `public_access` | Boolean, false by default. Only a reviewed frontend may set true. |
| `scaling` | Object with whole numbers. Per revision, `min_instances` defaults to 0 and cannot exceed `max_instances` (1–20, default 3). Per-instance `concurrency` allows 1–1000 requests, default 40. |
| `network` | Backend requires an object containing `network_id` and `subnet_id` from the same network module. The subnet must follow its `NAME-subnet` convention. Frontend requires null (default). |
| `secret_env` | Backend-only map, empty by default. Use uppercase environment names and objects containing a same-project `secret_id` from `secret_ids` and a positive integer `version`. Keep payloads out of Terraform. |

`service_name` identifies the IAM target. `service_url` is the provider's canonical service URI and the backend token audience.

## Before deployment

1. Follow the [API matrix](../../docs/networking.md#api-ownership). Enable `run.googleapis.com` and Artifact Registry, plus Compute Engine and Service Networking for the backend path and Secret Manager for referenced secrets. Confirm the Cloud Run service agent can use the subnet and pull the images.
2. Scope deployment permissions to the service, repository read and [iam.serviceAccounts.actAs](https://docs.cloud.google.com/run/docs/configuring/services/service-identity) on the selected runtime account. Review additional permissions and organization policy before changing the invoker check. Grant the backend Secret Accessor only on selected secrets. [Pin versions](https://docs.cloud.google.com/run/docs/configuring/services/secrets) and roll out a new revision on rotation. Retain prior versions for approved rollbacks.
3. Both managed HTTPS endpoints accept network traffic. IAM controls invocation. Audit inherited grants and forbid broad backend invokers. Grant the frontend identity `roles/run.invoker` on the backend service alone. The proxy must allowlist destinations, strip inbound service credentials and obtain a [Google ID token](https://docs.cloud.google.com/run/docs/authenticating/service-to-service) for the backend `service_url` without a request path. Send it in `X-Serverless-Authorization` when preserving user authorization. FastAPI must authorize each user separately. Keep service tokens out of the browser.
4. The backend uses [Direct VPC egress](https://docs.cloud.google.com/run/docs/configuring/vpc-direct-vpc) for private ranges with the `cloud-sql-client` tag. Other outbound traffic can bypass VPC controls. Budget [subnet addresses](../../docs/networking.md#address-plan) and [database connections](../../docs/cost-estimation.md) across old and new revisions, including retained addresses. Nonzero minimums increase idle costs. Revision limits do not cap total spend.
5. Before retirement, review dependencies and record any approved change to deletion protection separately. This module exposes no bypass switch.

## Verification

Follow [local validation](../../AGENTS.md#validation-once-terraform-exists) with `TARGET=modules/cloud_run`. The [mock suite](tests/cloud_run.tftest.hcl) covers three service profiles and 30 rejection cases. A temporary caller also passed a mocked plan using both examples and all three upstream modules. [CKV2_LOCAL_2](../../.checkov/policies/cloud_run_invoker.yaml) checks the default invoker setting. See [ADR 0010](../../docs/adr/0010-cloud-run-invocation.md) for coverage limits.

In an authorized environment, verify effective IAM, anonymous and wrong-audience denial, user isolation, image provenance, secret startup and rotation, network reachability and peak rollout capacity. Application wiring and IAM grants remain outside this module.
