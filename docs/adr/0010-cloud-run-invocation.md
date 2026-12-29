# 0010. Keep Cloud Run invocation authenticated by default

**Accepted for the [Cloud Run module](../../modules/cloud_run/README.md) · Phase 3 · [Issue #19](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/19)**

## Context

[ADR 0003](0003-runtime-and-data-path.md) calls for a server-side frontend proxy that invokes a reachable, authenticated backend. Internal-only ingress would require different routing. A shared runtime account could give the frontend database and secret access.

## Decision

Use one service module with explicit roles and separate caller-supplied accounts. Keep managed HTTPS ingress reachable. Only an explicit public frontend may [disable the Invoker IAM check](https://docs.cloud.google.com/run/docs/securing/managing-access). Avoid adding a persistent public IAM binding. Keep caller grants outside the module. Require the backend network outputs and [connector tag](0008-private-services-egress.md). Restrict pinned secret references to the backend.

Use revision-level bounds with scale-to-zero and a default maximum of three. Limit each revision to 20 instances to match the initial address planning scenario. Review concurrency, pool capacity and overlapping revisions before increasing that ceiling.

## Consequences and verification

Disabling the check allows anonymous access. Organization policy can prohibit it. A role string cannot prove which image or identity the caller selected. Future roots must verify distinct accounts, approved digests and backend role assignment. Audit inherited IAM permissions even when the check is enabled.

Checkov 3.4.15's CKV_GCP_102 targets v1 IAM resources. The local v2 policy requires the check on by default. Scanning a resolved public frontend can flag the opt-in and requires review before deployment. The [mocked plans](../../modules/cloud_run/tests/cloud_run.tftest.hcl) verify both frontend modes, backend denial of public access and network isolation. Verify actual token, user and network boundaries in an authorized environment.
