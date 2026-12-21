# terraform-gcp-infrastructure

A reusable Terraform blueprint for running a full-stack application on Google Cloud. The goal is to let teams deploy the same application to development, staging and production while keeping each environment's data, identities and Terraform state separate.

**Status — Phase 2 · Core Infrastructure in progress.** The [Artifact Registry](modules/artifact_registry/README.md), [application storage](modules/storage/README.md) and [Secret Manager](modules/secret_manager/README.md) modules include mocked Terraform tests. Environment roots, workflows and demo services are pending. Reading and reviewing the foundation requires no Google Cloud account.

## What the blueprint will support

- Two Cloud Run services. A server component beside the React frontend will call a FastAPI backend using a short-lived identity token.
- PostgreSQL on Cloud SQL over private networking, a private application bucket and versioned container images in Artifact Registry.
- Separate runtime identities, Secret Manager references and keyless GitHub Actions authentication.
- Independent GCS backends, Cloud Logging, Cloud Monitoring and per-environment budget alerts.

A single region per environment is the starting point. Multi-region failover, organization provisioning and a production availability guarantee are outside the initial scope. The Docker-based demo belongs to Phase 7.

## Review the foundation

1. Follow the request and dependency diagrams in the [architecture](docs/architecture.md).
2. Review [trust boundaries and recovery](docs/security.md) and fill in the [cost worksheet](docs/cost-estimation.md) before proposing a deployment.
3. Read the [decision records](docs/adr/README.md) and [phase gates](ROADMAP.md). The roadmap links the seven foundation issues.
4. Follow the [contribution rules](AGENTS.md). Run the checks below from the repository root.

```sh
git status --short --branch
git diff --check
git diff --cached --check
git check-ignore -v --no-index sample.tfstate local.tfvars dev.tfbackend gha-creds-test.json
```

Each sample should match an ignore rule. Also check that `git check-ignore --no-index .terraform.lock.hcl` prints nothing and exits with status 1. Preview both Mermaid diagrams and follow local links. Never use a real credential as a test fixture.

## Toolchain and validation

| Tool | Baseline | Enforcement |
| --- | --- | --- |
| Terraform CLI | [1.16.3](https://releases.hashicorp.com/terraform/1.16.3/) | [Version file](.terraform-version). Future roots will require `= 1.16.3`. |
| Google provider | [hashicorp/google 8.12.0](https://releases.hashicorp.com/terraform-provider-google/8.12.0/) | Proposed first selection under `~> 8.12.0` with a reviewed lock file per root. Tested in the storage module. Environment locks are pending. |
| TFLint | [0.66.0](https://github.com/terraform-linters/tflint/releases/tag/v0.66.0) | [Configuration](.tflint.hcl) pins [Google rules 0.41.0](https://github.com/terraform-linters/tflint-ruleset-google/releases/tag/v0.41.0). |
| Checkov | [3.4.15](https://pypi.org/project/checkov/3.4.15/) | [Terraform checks](.checkov.yaml) with local policies and no soft failure. |

To check the tool configuration, install the listed versions from their publishers, then run the following. The first TFLint initialization downloads a plugin. No Google credentials are required.

```sh
terraform version
tflint --init
tflint --version
checkov --config-file .checkov.yaml --show-config
```

Use the [validation sequence](AGENTS.md#validation-once-terraform-exists) with each module path, for example `TARGET=modules/secret_manager`. It covers formatting, provider schemas, lint, security checks and mocked tests.

## License

[MIT](LICENSE).
