# Security model

**Design requirements.** The [Phase 3 API ownership and privilege boundaries](networking.md#api-ownership) assign privileged operations to the bootstrap and identity administrators. No IAM policies, firewall rules, secrets, trust providers or workflows have been deployed.

Protect four assets independently — application data, infrastructure state, the software supply chain and the identities allowed to change them. Assume forked pull requests, browser input, image tags and log fields are untrusted.

## Identity boundaries

Use user-managed accounts per purpose and environment. The [access matrix](iam.md#access-matrix) details ownership, denied actions and the limits of [mocked checks](../tests/iam/README.md). The table lists starting grants to test against the operations actually performed. Remove unused permissions and avoid project-wide Owner, Editor and broad default service accounts.

| Principal | Minimum intended scope | Verify denial |
| --- | --- | --- |
| Bootstrap operator | Time-limited project, API, state bucket and initial IAM administration | No standing application deployment access after handoff |
| Terraform deployer | Its state bucket, required resource operations and `iam.serviceAccounts.actAs` on explicitly assigned runtime identities | No other environment, billing administration, trust edits, bucket administration or secret payload reads |
| Image publisher | `roles/artifactregistry.writer` on its target Docker repository | Cannot deploy services or read state |
| Cloud Run service agent | Platform-managed image retrieval, repository reader only where needed | Application code has no registry writer permissions |
| Frontend runtime | `roles/run.invoker` on the backend service | No database, state, secret or application bucket access |
| Backend runtime | `roles/cloudsql.client` and `roles/cloudsql.instanceUser` with exact instance conditions, a matching IAM DB user and explicit schema grants | No database ownership, schema migration, state or secret administration |
| Migration runner | Separate conditional Cloud SQL grants, IAM login and application schema changes | No runtime impersonation, state or general database administration |
| Backend data access | `roles/secretmanager.secretAccessor` on each required secret, object viewer or creator only where needed on the application bucket | No unrelated secret versions, bucket IAM changes or object deletion by default |
| Billing operator | Budget management at the narrowest supported scope and approved notification channels | No state or application data access |

The deployer can change code running as an application identity. Treat it as privileged even without direct data access. Separate project-level IAM grants, federation trust and privileged service account creation from routine resource changes. Have an approved operator manage these prerequisites if a grant would let a deployer escalate itself. Never let a job change its own trust policy.

## Authentication and CI

- Local validation requires no ADC. For approved future operations, start with an individual identity, MFA and [ADC impersonation](https://cloud.google.com/docs/terraform/authentication). Grant token creation only on the intended account for the required period. Check both backend and provider identities.
- Pull request checks get read-only source access. Withhold `id-token: write`, cloud credentials and privileged repository secrets. Do not run untrusted changes in `pull_request_target` or reuse untrusted plans, caches or artifacts in a privileged job.
- Only a reviewed workflow on a protected ref may request an OIDC token. Give that job `contents: read` and `id-token: write`, subject to environment approval. Pin third-party actions by full commit SHA. Protect changes to workflows and Terraform code.
- Use issuer `https://token.actions.githubusercontent.com` and the intended WIF provider audience. Map `google.subject` from `assertion.sub`. Restrict numeric `repository_owner_id` and `repository_id`, protected `ref`, allowed `event_name`, `workflow_ref` and the expected `environment`. Reject absent required claims. Review `job_workflow_ref` for reusable workflows.
- Bind `roles/iam.workloadIdentityUser` on the specific target service account to the restricted federated principal set. Isolate pools per environment so another provider cannot satisfy an equivalent binding. The trusted job uses short-lived credentials and a clean workspace. Serialize writers by environment.
- Promote the same reviewed image digest. Recompute any authorized plan for the destination, review changes and approvals, and prevent plan files from entering public artifacts. Keep deployments disabled until denial tests pass.

See [ADR 0004](adr/0004-keyless-delivery.md) and the [Google WIF deployment guide](https://cloud.google.com/iam/docs/workload-identity-federation-with-deployment-pipelines).

## Network and application controls

Follow the [address plan](networking.md#address-plan) and [invocation and database rules](networking.md#invocation-and-database-access). Use a custom-mode VPC and a regional subnet sized for multiple revisions. Reserve a non-overlapping private service range. Apply targeted egress controls for backend-to-database traffic. Account for the connector's required control and data ports before restricting egress. Private-range routing leaves other outbound traffic outside the VPC firewall path. Document any need for all-traffic inspection and its NAT costs.

Enforce the invoker check on the backend. Allowlist frontend proxy routes, methods and destination. Drop inbound service identity headers. Keep user credentials separate from the Google service token, for example by using `X-Serverless-Authorization` for service identity. Check user permissions for every protected operation. Test for request forgery, unauthenticated writes and access across users. No service token may reach browser JavaScript.

Use private SQL connectivity with automatic IAM database authentication. Keep schema migrations under a separate identity. Require production backups, point-in-time recovery, deletion protection and a successful restore exercise before launch. Agree on data loss and recovery time targets first.

## State, storage and secret handling

- Apply uniform bucket-level access and public access prevention to state and application buckets. Keep them separate with different principals and retention. Enable state versioning and rehearse [lock and recovery procedures](adr/0002-state-bootstrap.md).
- Terraform owns secret containers, references and narrowly scoped bindings. A separate authorized writer supplies and rotates payloads outside Terraform. Do not create or read secret versions through Terraform. Pin version numbers, verify a new revision, then disable the old version after the rollback window.
- [Sensitive Terraform values](https://developer.hashicorp.com/terraform/language/manage-sensitive-data) may still persist in state and plans. Never put credentials in inputs, backend files, outputs, command arguments, debug logs, PRs or issue bodies. Check staged changes for sensitive content even when ignore rules are present.
- Log request IDs, status, latency and revision. Redact cookies, tokens, bodies, database parameters and personal data. Limit access to audit logs and state generations. Review data access audit coverage, retention and costs explicitly.

## Evidence and response

Before enabling deployments, record sanitized results for each denial in the table, WIF claim mismatch tests and anonymous backend rejection. Check that expected calls succeed too. Test lock contention, restoration of an older state generation, database recovery and secret rotation separately in a disposable environment.

If a credential or sensitive artifact leaks, stop affected jobs, revoke the trust or grant, rotate exposed material, restrict affected artifacts and preserve audit evidence. Check active sessions, revisions and state history for unintended changes before restoring access. Report privately to the project owner or use GitHub private vulnerability reporting if enabled. Never post exploit details or sensitive evidence in public issues.

Additional references include [Secret Manager best practices](https://cloud.google.com/secret-manager/docs/best-practices) and [service-to-service authentication](https://cloud.google.com/run/docs/authenticating/service-to-service).
