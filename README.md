# terraform-gcp-infrastructure

A reusable Terraform blueprint for running a full-stack application on Google Cloud. The goal is to let teams deploy the same application to development, staging and production while keeping each environment's data, identities and Terraform state separate.

**Phase 4 · Multi-Environment Configuration in progress.** The [environment inventory and GCS bootstrap runbook](docs/environment-bootstrap.md) describe the planned isolation boundaries. Six Terraform modules and the IAM fixture passed 133 local tests in the [Phase 3 review](docs/phase-3-review.md). No Google Cloud resources were deployed.

## Available modules

| Module | What it manages | Outputs |
| --- | --- | --- |
| [Artifact Registry](modules/artifact_registry/README.md) | A regional Docker repository with cleanup in dry-run mode by default | `repository_uri` |
| [Cloud Storage](modules/storage/README.md) | A private application bucket with versioning and a separate caller-supplied log destination | `bucket_name` |
| [Secret Manager](modules/secret_manager/README.md) | Protected containers with automatic or explicit replication. An external writer supplies versions. | `secret_ids` |
| [Network](modules/network/README.md) | Custom VPC, backend subnet, private services access and egress rules | `network_id`, `subnet_id` |
| [Cloud SQL](modules/cloud_sql/README.md) | Private PostgreSQL instance and application database | `instance_connection_name`, `database_name` |
| [Cloud Run](modules/cloud_run/README.md) | Authenticated frontend or backend service with a digest-pinned image and [typed runtime inputs](modules/cloud_run/README.md#application-configuration) | `service_name`, `service_url` |

Each module README includes a synthetic example, API prerequisites and caller responsibilities. The repository has no deployable environment root. Review the [address plan, API ownership and security boundaries](docs/networking.md) before integration. The [IAM contracts](docs/iam.md) have [mocked tests](tests/iam/README.md). Account creation and environment assignments remain pending.

## Planned integration

- Two Cloud Run services. A server component beside the React frontend will call a FastAPI backend using a short-lived identity token.
- PostgreSQL on Cloud SQL over private networking, a private application bucket and versioned container images in Artifact Registry.
- Separate runtime identities, Secret Manager references and keyless GitHub Actions authentication.
- Independent GCS backends, Cloud Logging, Cloud Monitoring and per-environment budget alerts.

A single region per environment is the starting point. Multi-region failover, organization provisioning and a production availability guarantee are outside the initial scope. The Docker-based demo belongs to Phase 7.

## Review the foundation

1. Follow the request and dependency diagrams in the [architecture](docs/architecture.md).
2. Review [trust boundaries and recovery](docs/security.md) and fill in the [cost worksheet](docs/cost-estimation.md) before proposing a deployment.
3. Read the [decision records](docs/adr/README.md) and [phase gates](ROADMAP.md). The roadmap links each phase to its verification criteria.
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
| Google provider | [hashicorp/google 8.12.0](https://releases.hashicorp.com/terraform-provider-google/8.12.0/) | All six modules declare `>= 8.12.0, < 9.0.0` and were tested with 8.12.0. Future roots will use `~> 8.12.0` with reviewed lock files. |
| TFLint | [0.66.0](https://github.com/terraform-linters/tflint/releases/tag/v0.66.0) | [Configuration](.tflint.hcl) pins [Google rules 0.41.0](https://github.com/terraform-linters/tflint-ruleset-google/releases/tag/v0.41.0). |
| Checkov | [3.4.15](https://pypi.org/project/checkov/3.4.15/) | [Terraform checks](.checkov.yaml) with local policies and no soft failure. |

To check the tool configuration, install the listed versions from their publishers, then run the following. The first TFLint initialization downloads a plugin. No Google credentials are required.

```sh
terraform version
tflint --init
tflint --version
checkov --config-file .checkov.yaml --show-config
```

Follow the [validation sequence](AGENTS.md#validation-once-terraform-exists) for each module and the `tests/iam` fixture. The [Phase 3 commands](docs/phase-3-review.md#reproduce-the-review) cover all seven targets. For `TARGET=modules/network`, also [review the dependency graph](modules/network/README.md#local-verification).

## License

[MIT](LICENSE).
