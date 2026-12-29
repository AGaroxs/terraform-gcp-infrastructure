# 0012. Pass application identifiers through typed Cloud Run inputs

**Accepted for [issue #29](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/29) · Phase 4**

## Context

The proxy needs the backend origin for requests and token audience. The API needs private SQL connection metadata and an application bucket. The [Phase 3 review](../phase-3-review.md#handoff) identified these missing inputs. The two services must start without granting the deployer authority over its own permissions.

## Decision

Add an optional `runtime` object to [Cloud Run](../../modules/cloud_run/README.md#inputs-and-outputs). Standalone calls can omit it. Environment roots must supply it for both application services. A configured frontend uses the `web` image and receives only `BACKEND_URL`. A configured backend uses `api` and receives `INSTANCE_CONNECTION_NAME`, `DATABASE_NAME` and `BUCKET_NAME`. Use the producing modules' outputs directly. These values are visible in plans and state.

Reserve those four names for this contract, even on standalone services. Rename any conflicting secret environment keys before upgrading. Keep secret payloads outside Terraform. The backend retains numeric [Secret Manager references](https://docs.cloud.google.com/run/docs/configuring/services/secrets). A generic string map would make it easy to mix secrets, identifiers and platform settings. A wrapper that also manages grants would cross the [operator boundary](0011-iam-ownership.md).

## Ordering and ownership

Follow the [assignment sequence](../iam.md#assignment-sequence). The administrator provisions distinct accounts before either service. The operator binds the pre-existing frontend account to the authenticated backend by service name. The frontend consumes the backend service URL and waits for grant verification. The grant must never depend on a frontend service output. With separate operators, enforce the handoff through release approval. A URL reference alone cannot establish IAM readiness.

## Verification and limits

The [runtime suite](../../modules/cloud_run/tests/runtime.tftest.hcl) checks role-specific values, swapped image paths, invalid inputs, reserved names, secret collisions and version pins. The [IAM fixture](../../tests/iam/tests/grants.tftest.hcl) rejects reuse across all three workload account pairs. A single service cannot compare sibling identities. Each future root must check the complete account inventory, approved digest per role and ownership of the referenced resources. An image path cannot prove provenance and a valid [Cloud Run origin](https://docs.cloud.google.com/run/docs/triggering/https-request) cannot prove the receiving service belongs to the right project.

A temporary mocked composition of all six modules and one additive invoker grant passed with 14 planned resources. To repeat the ordering check, use the [combined review procedure](../phase-3-review.md#reproduce-the-review) with the current Cloud Run example. Mock the instance connection name and service URI during plan. In the disposable caller model the operator's `google_cloud_run_v2_service_iam_member` with `name = module.backend.service_name`, `roles/run.invoker` and the same independently supplied frontend email. Make the frontend depend on that member for the test. Inspect `terraform graph -type=plan` after backend-disabled initialization. The grant depends on the backend name and account, and the frontend depends on the grant and backend URL. Check both network output edges and the SQL and storage inputs on the backend.

No privileged binding is created by the module. Effective access, propagation, wrong-audience denial and application startup remain live checks under separate authorization.
