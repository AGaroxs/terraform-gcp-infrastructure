# Phase 3 review and handoff

[Issue #21](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/21) · 2026-12-29 · [Reviewed revision ca7e331](https://github.com/AGaroxs/terraform-gcp-infrastructure/commit/ca7e33198a738ccf391a2ef461e795ae469efa9f)

**Local exit criteria met.** The six modules and IAM fixture are ready for Phase 4 composition. No environment root, live plan, cloud credentials, IAM changes or provisioning were involved. Deployment readiness remains unverified.

## Validation evidence

Terraform 1.16.3 ran against a clean Git export on Windows AMD64. Backend-disabled initialization used a local Google 8.12.0 package. Each temporary lock matched the previously verified package checksum from the [Phase 2 review](phase-2-review.md#validation-evidence). Local installation did not independently verify a signature. TFLint 0.66.0 loaded Google rules 0.41.0. Checkov 3.4.15 scanned the repository with both local policies.

| Target and suite | Format | Init | Validate | TFLint findings | Checkov pass / skip | Valid | Rejected | Assert blocks |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| [Artifact Registry](../modules/artifact_registry/tests/artifact_registry.tftest.hcl) | Pass | Pass | Pass | 0 | 1 / 0 | 2 | 10 | 17 |
| [Storage](../modules/storage/tests/storage.tftest.hcl) | Pass | Pass | Pass | 0 | 5 / 0 | 2 | 11 | 5 |
| [Secret Manager](../modules/secret_manager/tests/secret_manager.tftest.hcl) | Pass | Pass | Pass | 0 | 1 / 0 | 2 | 10 | 3 |
| [Network](../modules/network/tests/network.tftest.hcl) | Pass | Pass | Pass | 0 | 35 / 0 | 3 | 21 | 10 |
| [Cloud SQL](../modules/cloud_sql/tests/cloud_sql.tftest.hcl) | Pass | Pass | Pass | 0 | 24 / 2 | 3 | 18 | 6 |
| [Cloud Run](../modules/cloud_run/tests/cloud_run.tftest.hcl) | Pass | Pass | Pass | 0 | 1 / 0 | 3 | 30 | 6 |
| [IAM fixture](../tests/iam/tests/grants.tftest.hcl) | Pass | Pass | Pass | 0 | 7 / 0 | 2 | 16 | 7 |
| **Total** | | | | **0** | **74 / 2** | **17** | **116** | **54** |

All **133 runs passed**. Rejection runs passed by reporting the expected validation or precondition failure. Compound assertions count once. Checkov reported zero failures and zero parsing errors. The additional temporary composition below is excluded from the totals.

## Contract review

- **Network readiness.** [Network validation](../modules/network/variables.tf) and [resource preconditions](../modules/network/main.tf) reject host bits, intersection in either direction, equal ranges and insufficient usable addresses. The combined plan used `10.40.0.0/25` and a separate `10.41.0.0/16` allocation. The graph traced the SQL instance through `var.private_network` to `module.network.network_id`, then to the Service Networking connection, both firewall rules and the PSA allocation. Rebuilding the ID in a root loses this ordering. Terraform cannot establish external route availability.
- **Data path.** The combined plan showed SQL public IPv4 disabled, the supplied private network, backend `PRIVATE_RANGES_ONLY` and the `cloud-sql-client` tag. Both network outputs feed the backend. The frontend has no VPC attachment. The PSA deny rule has priority 1000 and the tagged TCP 3307 exception has priority 900. Other egress can bypass the VPC. Verify effective rules and connector HTTPS access separately.
- **Invocation.** Both services kept the Invoker IAM check enabled. Network ingress accepts requests. The Cloud Run suite allows explicit public frontend access and rejects that setting on the backend. Only the proxy should use the canonical backend URL as token audience. The application must separately authorize users.
- **Grants.** The [access matrix](iam.md#access-matrix) distinguishes intended permissions from effective access. The separate fixture restricts invocation to the frontend, storage to requested viewer or creator roles, secret access to a selected version and SQL connection and login to the backend and migration accounts on the named instance. Negative tests reject anonymous or broad invocation, account reuse and excess roles. PostgreSQL schema privileges remain an operator responsibility.
- **Recovery.** Production tests reject disabled deletion protection, disabled PITR and fewer than seven retained backups. Daily backups are fixed on. The instance has Terraform and API protection and the database uses `PREVENT`. The root must pass the correct environment. These controls cannot prevent SQL-level drops or prove recovery. Zonal availability is the default.

## Scanner limits

- The [core coverage gaps](phase-2-review.md#checkov-findings-and-limits) still apply, including optional CMEK, log delivery and external secret versions.
- Of 35 network checks, 32 inspect ingress on egress resources. The mocked assertions verify direction, destination, priorities, tag and port.
- SQL checks cover the default instance configuration. The application database and alternate engine require Terraform tests. Retain only the two [ADR 0009 exceptions](adr/0009-private-postgresql.md) for `CKV_GCP_111` and `CKV_GCP_145` because SQL text can disclose credentials. The module maintainers must reassess by 2027-03-31 or before deployment, whichever comes first. Error logs still require inspection.
- [CKV2_LOCAL_2](../.checkov/policies/cloud_run_invoker.yaml) checks the default invoker setting. Review any resolved public frontend explicitly. IAM checks cover the repository, bucket and project member declarations. They do not establish v2 invocation, secret condition evaluation, SQL login or inherited access.

## Connection and address budget

Use the [cost worksheet](cost-estimation.md#capacity-and-reliability) with the default backend maximum of three instances per revision. Assume one pool per worker, two workers per instance and two overlapping revisions. These are synthetic planning numbers. The application does not yet configure pools.

| Consumer | Calculation | Connections |
| --- | --- | ---: |
| Steady pools across both revisions | 2 × 3 × 2 × 3 | 36 |
| Overflow | 2 × 3 × 2 × 1 | 12 |
| Temporary scale above the limit | 1 extra instance per revision × 2 revisions × 2 workers × 4 | 16 |
| Migration runner | One bounded pool | 4 |
| Administration and reserved slots | Planning allowance | 12 |
| **Total** | **48 workload + 32 reserve** | **80** |

For `db-custom-1-3840` (3.75 GiB), the [Cloud SQL PostgreSQL flag table](https://docs.cloud.google.com/sql/docs/postgres/flags) suggests a default `max_connections` of 100. That leaves **20 slots** under these assumptions. Before rollout, check `SHOW max_connections`, reserved slots and actual competing sessions. Adjust allowances and load-test CPU, memory and pool wait times. [Cloud Run may exceed configured limits](https://docs.cloud.google.com/run/docs/configuring/max-instances). Concurrency 40 is a request limit, not a pool size.

At the module ceiling of 20 instances per revision, the same pools need **320 connections before reserves**. Do not promote that setting against a 100-slot database. Reduce parallelism or pool sizes, or review a larger tier and its cost.

For the [development subnet](networking.md#rollout-capacity), a /25 has 124 usable addresses. Using the [Direct VPC allocation model](https://docs.cloud.google.com/run/docs/configuring/vpc-direct-vpc), round twice each revision's instance count up to blocks of 16. At three instances, two revisions consume 32 addresses. Reserving another block leaves **76**. At 20, two revisions consume 96 and leave **12** after the reserve. Three such revisions require 144 before reserve. Count migration clients and retained addresses for up to 20 minutes. Delay another rollout or resize when the budget fails.

## Handoff

| Phase and owner | Required evidence before relying on the control |
| --- | --- |
| 4 · Platform and identity administrators | Isolate projects, accounts, GCS state and provider locks. Test locking, recovery, cross-environment denial and each [matrix row](iam.md#deferred-verification), including inherited roles and actual condition evaluation. Verify cost approval and API prerequisites first. |
| 4 · Network and database operators | Check existing routes and PSA space, private connector success, rejection of untagged clients and direct database connections, rollout headroom and actual SQL limits. Review HA, recovery targets and production protections. |
| 4 · Root maintainers | Pass network outputs directly. Validate role-to-image mapping, distinct identities and pinned secret versions. Define how to supply the backend URL and database identifiers to applications. The current Cloud Run module exposes secret references only for environment variables. |
| 7 · Application and security teams | Verify valid service tokens, anonymous and wrong-audience denial, user isolation, proxy destination restrictions, secret rotation and runtime DDL denial. Exercise retries and concurrent revisions under load. |
| 7 · Database and release operators | Exercise regional failover on an HA test instance, backup restore and PITR against measured recovery targets. Roll back a revision with retained digests, compatible schema and authorized prior secret versions. Verify records and access after recovery. |

## Reproduce the review

Use a clean checkout without credentials. Follow the [test safety rules](../AGENTS.md#validation-once-terraform-exists) first. Review every suite for mocked providers and plan-only commands. The following commands use registry installation. Confirm provider selection and hashes against the tested baseline before running tests.

```sh
set -eu
terraform fmt -check -recursive -diff
tflint --init
checkov --config-file .checkov.yaml -d .
for target in modules/artifact_registry modules/storage modules/secret_manager modules/network modules/cloud_sql modules/cloud_run tests/iam; do
  terraform -chdir="$target" init -backend=false -input=false
  terraform -chdir="$target" validate
  tflint --chdir="$target" --config="$PWD/.tflint.hcl"
done
```

After reviewing the temporary locks, run `terraform -chdir="$target" test` for each target above. Reject empty scans or test runs.

For the separate composition check, use a disposable copy. Combine the [Cloud SQL](../modules/cloud_sql/README.md) network and SQL example with both [Cloud Run calls](../modules/cloud_run/README.md), a registry named `apps`, a secret container named `app_token` and the [storage example](../modules/storage/README.md) with bucket `example-dev-app-objects`. Use the same development project and region throughout. Match the source paths and module names to the Cloud Run references. Mock Google during plan with the [network suite's IDs](../modules/network/tests/network.tftest.hcl). After backend-disabled initialization, inspect `terraform graph -type=plan` and run one mocked `command = plan` test with assertions on both service names, database name and bucket name. The reviewed plan passed with 13 resources. Keep raw plans private.
