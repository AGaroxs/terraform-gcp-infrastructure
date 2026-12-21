# 0004. Use short-lived identities for Terraform and delivery

**Accepted for design · Phase 1**

## Context

An open source repository receives code from untrusted branches and forks. A reusable deployment key would outlive a job and complicate revocation. Repository names can also change owners.

## Decision

Local operators use Application Default Credentials (ADC) with short-lived impersonation of an approved identity. GitHub Actions will exchange GitHub OIDC tokens through Workload Identity Federation (WIF) and impersonate a dedicated environment identity. Maintain trust outside the workload root. Limit trust by numeric repository and owner IDs, workflow, protected ref, event and GitHub environment. Constrain audience and issuer. Grant no cloud credentials to pull request checks.

## Alternatives and consequences

Stored JSON keys require distribution, rotation and revocation. Direct grants to federated principals avoid impersonation but require reviewing support across the backend and all target APIs. Impersonation provides one stable principal per job purpose and environment. It requires strict controls on who can impersonate each account and who can edit workflow files.

## Verification

Inspect the effective claim set for each trusted workflow without recording tokens. Test wrong owner, fork, pull request, branch, workflow and environment individually. Each must fail. Require production approval before a token is requested. Verify a trusted run can use only its assigned identity and state bucket.

See Google's guidance on [Terraform authentication](https://cloud.google.com/docs/terraform/authentication) and [WIF for deployment pipelines](https://cloud.google.com/iam/docs/workload-identity-federation-with-deployment-pipelines).
