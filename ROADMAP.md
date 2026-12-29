# Delivery roadmap

**Phases 1–3 complete.** The [Phase 3 review](docs/phase-3-review.md) records the local evidence. Phase 4 will compose the modules in separate environment roots. Live IAM assignments, deployment workflows and operational verification remain pending.

## 1. Project Foundation

**Dependencies** — empty local workspace and the matching empty GitHub repository with Issues enabled. Initial inspection found no tracked code, commits, workflows or existing issues.

| Task | Deliverable | Verification |
| --- | --- | --- |
| [#1 Repository baseline](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/1) | [README](README.md), [agent rules](AGENTS.md), [MIT license](LICENSE), Git and editor settings | Confirm scope, English content, clean diffs, excluded state and trackable locks. |
| [#2 Architecture](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/2) | [Module contracts and flows](docs/architecture.md), [runtime ADR](docs/adr/0003-runtime-and-data-path.md) | Parse two Mermaid diagrams. Trace a browser request and the prerequisites for each service. |
| [#3 State and bootstrap](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/3) | [Environment ADR](docs/adr/0001-environment-isolation.md) and [GCS ADR](docs/adr/0002-state-bootstrap.md) | Identify the bucket creator, writer, lock behavior and recovery owner for each root. |
| [#4 Security](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/4) | [Security model](docs/security.md) and [delivery ADR](docs/adr/0004-keyless-delivery.md) | Review grants, denied actions, trust claims and secret rotation boundaries. |
| [#5 Cost controls](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/5) | [Estimation worksheet](docs/cost-estimation.md) | Recalculate the SQL and connection examples. Confirm each alert has a response. |
| [#6 Validation](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/6) | Version, lint and scan configuration | Verify tool versions and configuration loading. Separate empty targets from actual test results. |
| [#7 Handoff](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/7) | This roadmap and the [ADR index](docs/adr/README.md) | Follow local links, check all eight gates and review the first commit for sensitive files. |

**Exit criteria**

- [x] The seven issues map to reviewed files and verifiable tasks. Every local link resolves and both diagrams parse.
- [x] Terraform version, TFLint plugin loading, Checkov settings, ignore behavior and Git whitespace checks are recorded.
- [x] No infrastructure, provider lock generated without a root, workflow, real project settings, credentials or state files are included.

**Foundation review · 2026-12-21**

Terraform CLI matched 1.16.3. TFLint 0.66.0 loaded the Google 0.41.0 ruleset. Checkov 3.4.15 loaded the Terraform policy configuration. Both Mermaid diagrams parsed. Local link, Git whitespace and ignore checks passed, including nested lock files. At the end of Phase 1 there were no Terraform targets. The Phase 2 review below covers the first three modules.

## 2. Core Infrastructure

**Dependencies** — Phase 1 design, toolchain and module contracts.

| Issue | Delivered scope | Caller responsibility |
| --- | --- | --- |
| [#8](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/8) | [Docker repository](modules/artifact_registry/README.md) | Scope access and protect deployed and rollback images before enabling cleanup. |
| [#9](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/9) | [Application storage](modules/storage/README.md) | Supply a separate private log destination under [ADR 0005](docs/adr/0005-application-storage.md). |
| [#10](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/10) | [Secret containers](modules/secret_manager/README.md) | Supply and rotate versions externally under [ADR 0006](docs/adr/0006-secret-containers.md). |
| [#11](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/11) | [Phase 2 validation and handoff](docs/phase-2-review.md) | Carry the documented risks into Phase 3 and future live checks. |

**Exit criteria**

- [x] Each module passed recursive formatting, backend-disabled initialization, validation and TFLint. Checkov covered all three modules with seven passing checks and no skips. The review records the encryption coverage gap.
- [x] Mocked plan-only tests checked storage privacy, Docker repository format, retention settings, secret metadata and invalid inputs. All 37 runs passed.
- [x] Each module documents prerequisites, caller responsibilities, examples and outputs. The three README examples also passed independent mocked plans without cloud credentials.

## 3. Networking & Security

**Dependencies** — tested core contracts, address plan, [runtime design](docs/adr/0003-runtime-and-data-path.md) and [security model](docs/security.md).

| Issue | Scope | Status |
| --- | --- | --- |
| [#16](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/16) | [Address plan, API ownership and security boundaries](docs/networking.md) and [ADR 0007](docs/adr/0007-private-network-readiness.md) | Design documented |
| [#17](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/17) | [Custom VPC, backend subnet and private services access](modules/network/README.md) with [scoped egress](docs/adr/0008-private-services-egress.md) | Implemented and tested locally |
| [#18](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/18) | [Private Cloud SQL for PostgreSQL](modules/cloud_sql/README.md) | Implemented and tested locally |
| [#19](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/19) | [Reusable Cloud Run service](modules/cloud_run/README.md) | Implemented and tested locally |
| [#20](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/20) | [Identity and grant contracts](docs/iam.md) with [mocked denial tests](tests/iam/README.md) | Verified locally using synthetic bindings |
| [#21](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/21) | [Phase 3 verification and handoff](docs/phase-3-review.md) | Local review complete |

**Exit criteria**

- [x] Mocked plans and the dependency graph verify non-overlapping ranges, network readiness before SQL, disabled public database IPv4 and private-range backend egress.
- [x] Tests reject anonymous backend access, excessive service account grants and unsafe production deletion settings. Only the frontend may opt into public invocation.
- [x] The [access matrix](docs/iam.md#access-matrix), [connection budget](docs/phase-3-review.md#connection-and-address-budget) and [live checks deferred to Phases 4 and 7](docs/phase-3-review.md#handoff) are documented.

## 4. Multi-Environment Configuration

**Progress** — [#28](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/28) documents the [synthetic inventory, GCS bootstrap and offline mismatch rehearsal](docs/environment-bootstrap.md). [#29](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/29) adds [runtime inputs and operator sequencing](docs/adr/0012-runtime-configuration.md) verified with mocked plans. Environment roots and live verification remain pending.

**Dependencies** — Phases 2 and 3. Before any live work, require separate authorized projects, a cost estimate, a budget contact, initial alerts and the [bootstrap checklist](docs/adr/0002-state-bootstrap.md).

**Work** — Compose three thin roots with partial backends, distinct deployment identities and explicit differences in sizing and retention. Generate and review provider locks per root. Prepare an operator runbook and a promotion checklist. Use real approved image digests only when deploying services.

**Exit criteria**

- [ ] All roots validate independently and pass mocked tests. Checks reject repeated project, bucket or identity assignments and invalid environment settings.
- [ ] A configuration comparison identifies all intentional differences. No root reads another environment's state.
- [ ] In an authorized sandbox, demonstrate lock contention, recovery and denied cross-environment access. Keep live readiness pending until evidence exists.

## 5. CI/CD Automation

**Dependencies** — independently validated roots and a verified account and state boundary. Privileged jobs require operator-managed WIF, protected branches, approved environments and trusted reviewers.

**Work** — Add GitHub Actions for formatting, validation, TFLint, Checkov and mocked Terraform Test. Separate pull request checks, image publishing and protected infrastructure delivery. Pin actions, limit permissions, serialize writers and document rollback.

**Exit criteria**

- [ ] A clean change passes. Invalid HCL, a failed assertion and an insecure fixture each block a test change. Fork PRs have no cloud access.
- [ ] Wrong repository, owner, event, ref, workflow and environment fail federation. A trusted approved job obtains short-lived access only to its destination.
- [ ] Production requires approval. Logs and public artifacts contain no credentials, plans or state. Verify cancellation cannot start a second writer.

## 6. Monitoring & Cost Optimization

**Dependencies** — Phase 5 delivery controls, an authorized test environment, verified recipients and agreed cost and reliability targets.

**Work** — Add dashboards, structured logging guidance and alerts for errors, latency, database saturation, storage growth and budget thresholds. Maintain billing changes under separate privileges. Set retention rules and dry-run artifact cleanup.

**Exit criteria**

- [ ] Controlled errors and recovery generate expected signals and reach a verified channel. Sample logs pass redaction review.
- [ ] Review actual and forecast thresholds per project and confirm notification routing. Compare available billing data with the worksheet and assign variance follow-up.
- [ ] Cleanup previews preserve deployed and rollback images. Record retention, alert owners, response steps and review cadence.

## 7. Infrastructure Testing & Demo Application

**Dependencies** — Phases 2–6, approved sandbox costs, test images, synthetic data and explicit permission for integration work.

**Work** — Implement the React frontend with its server proxy and FastAPI backend, Docker images and PostgreSQL migrations. Extend mocked suites with integration, failure, restore and rollback scenarios. Exercise the pipeline in a disposable environment.

**Exit criteria**

- [ ] A browser request reaches FastAPI via the proxy and persists a synthetic record. Unauthorized requests, direct anonymous calls and disallowed destinations fail.
- [ ] Verify private database connectivity, least-privilege storage and secret access, rotation, scaling overlap and telemetry delivery.
- [ ] Demonstrate revision rollback and database restore against agreed targets. Record resource inventory, approved cleanup and residual charges.

## 8. Documentation & Release

**Dependencies** — previous phase evidence, security review, known limitations and a release candidate.

**Work** — Publish setup, migration, upgrade, rollback, recovery and cost instructions. Reconcile ADRs and diagrams with deployed behavior. Add contribution and vulnerability reporting guidance, a changelog and a versioned release.

**Exit criteria**

- [ ] A second maintainer reproduces local checks from a clean clone and follows an authorized sandbox walkthrough using only published instructions.
- [ ] Confirm examples are synthetic, links work, version constraints match locks and all required checks pass on the release commit.
- [ ] Document outstanding risks and compatibility. Verify the approved release tag, license and release notes against that commit.
