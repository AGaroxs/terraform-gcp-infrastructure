# 0001. Separate environment projects and Terraform roots

**Accepted for design · Phase 1**

## Context

Development mistakes must not modify production state, read production secrets or consume production database capacity. Independent configuration is also useful when production has different recovery objectives.

## Decision

Use one Google Cloud project, Terraform root, state bucket and deployment identity for each of development, staging and production. Compose shared local modules with explicit inputs. Keep one application state per environment until independent ownership or deployment cadence justifies another split. Promote code and image digests through review.

## Alternatives and consequences

CLI workspaces offer compact configuration but rely on workspace selection and do not enforce distinct credentials. A shared project lowers administrative effort but makes IAM and quota isolation harder. Separate projects require more bootstrap work and can increase costs when several databases run continuously. Compare roots for drift and keep application resources out of unused environments.

## Verification

Check all project, bucket and identity tuples for uniqueness before deployment. In an authorized sandbox, demonstrate that the development principal cannot list another bucket or modify another project. Review environment differences against a short list of permitted capacity, region and policy overrides.

See HashiCorp's [guidance on alternatives to CLI workspaces](https://developer.hashicorp.com/terraform/cli/workspaces).
