# Working in this repository

Read [the project status](README.md), [roadmap](ROADMAP.md) and [ADRs](docs/adr/README.md) before editing. Work within the requested phase and issue. Describe any gap between the design and the code in the same change.

## Boundaries

- During Phase 1, keep the repository limited to documentation, licensing and tool configuration. Do not create empty roots, placeholder modules, demo code or deployment workflows.
- Write code, comments, documentation, tests, issue text and commit descriptions in English. Use synthetic examples. Never copy employer identifiers, billing settings, credentials, state or real customer data.
- Default to local checks. Do not provision, destroy, migrate state, change IAM, run a live plan or access a cloud project without explicit scope and authorization. Never use service account keys.
- Inspect the working tree first. Preserve unrelated edits. Do not publish changes or close issues without authorization.
- Add or supersede an ADR when a change affects trust, state ownership, cost posture or a module contract shared by environments.

## Terraform conventions for future phases

- Keep provider configuration, backend selection and environment policy in roots. Use the [toolchain baseline](README.md#toolchain-and-validation). Each child declares its provider source and minimum tested version. Pass dependencies explicitly.
- Commit a generated `.terraform.lock.hcl` for every root. Review checksums and version changes. Upgrade intentionally in a dedicated change. Do not commit plugin directories or hand-write lock files.
- Use `snake_case` names and small, cohesive modules. Prefer typed objects over unstructured maps. Document units, allowed values, null behavior and safe defaults. Validate ranges, formats and incompatible settings. Add negative tests for rejected inputs.
- Export only documented IDs, names or URLs needed by a caller. Never return secret values, connection strings with credentials, private keys or entire resources. Review plans and state as sensitive material.
- Scope IAM to the narrowest resource and principal. Avoid authoritative policy replacement on shared resources. Require an explicit opt-in for public frontend access. Keep database public IP and anonymous backend access disabled.
- Separate configuration per environment. Never branch on a workspace name to choose a project or privilege. No cross-environment state reads.
- Prefer Terraform built-ins and local modules. Explain each new dependency, recurring charge and exception. Include a test, owner, rationale and review date for any narrowly scoped policy suppression.

## Validation once Terraform exists

From the repository root, run `terraform fmt -check -recursive -diff`. Initialize TFLint with `tflint --init`. Run `checkov --config-file .checkov.yaml -d .` and inspect coverage. Empty scans do not pass an issue's acceptance gate.

For each new or affected root and each independently testable module, use a clean checkout without cloud credentials. Set `TARGET` to its relative path. In a POSIX shell, run the following from the repository root.

```sh
terraform -chdir="$TARGET" init -backend=false -input=false
terraform -chdir="$TARGET" validate
tflint --chdir="$TARGET" --config="$PWD/.tflint.hcl"
```

Require a nonempty target containing Terraform files. Use `-lockfile=readonly` on initialization for existing locked roots in CI. Initial dependency installation needs network access to trusted registries. Review source URLs, provider versions and any lock changes before running tests.

Run `terraform -chdir="$TARGET" test` only after reviewing the suite for **mocked providers and plan-only runs**. Mock every provider alias, set `command = plan` on every run and exclude external commands, live data reads and integration tests. Terraform tests can create real resources by default. Keep live checks outside the default suite.

For documentation-only changes, follow the [foundation checks](README.md#review-the-foundation). Report commands, targets, skips and unresolved risks in the handoff. Never count a missing tool, zero assertions or a missing configuration as validation.

References include [Terraform validation](https://developer.hashicorp.com/terraform/cli/commands/validate), [mock providers](https://developer.hashicorp.com/terraform/language/tests/mocking) and [dependency locks](https://developer.hashicorp.com/terraform/language/files/dependency-lock).
