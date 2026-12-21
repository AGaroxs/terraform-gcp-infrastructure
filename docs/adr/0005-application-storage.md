# 0005. Keep application data and access logs separate

**Accepted for the storage module · Phase 2**

## Context

Application objects can be overwritten. Recovery and access logging both add storage costs. Data writers should have no ability to change the log destination or Terraform state.

## Decision

Require a distinct, caller-managed private log bucket for [Cloud Storage access logs](https://cloud.google.com/storage/docs/access-logs). Use the source bucket name as the log prefix. Keep destination IAM, retention and delivery checks with the environment owner. The application module never creates a second bucket or grants access.

Enable versioning and seven days of soft deletion. Expire only archived generations after 30 noncurrent days by default. Allow the caller to adjust this interval within 1–3650 days. Disable force deletion.

## Alternatives and consequences

Logging into the source bucket would mix application data with access records. Omitting logging would leave Checkov control CKV_GCP_62 unmet. A dedicated destination adds an environment prerequisite and storage charges but allows independent permissions and retention. Versioning adds costs proportional to overwrite volume. Review both costs before live use.

## Verification

Mocked plans check separation, access controls and lifecycle scope. In a future authorized environment, verify delivery, denial of application access to logs and recovery of a previous generation. No live controls have been verified.
