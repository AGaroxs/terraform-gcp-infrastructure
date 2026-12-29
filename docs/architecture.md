# Target architecture

**Phase 3 complete.** The [six modules](../README.md#available-modules) passed local validation. The [combined review](phase-3-review.md#contract-review) traces private networking through SQL and Cloud Run. The caller owns provider configuration and environment policy.

The [IAM fixture](../tests/iam/README.md) checks proposed grants against the [access matrix](iam.md#access-matrix). Both diagrams show the target deployment. The repository contains no environment roots, running services or deployment workflows. A fork supplies its own projects, region, costs and identities.

## One request in one environment

```mermaid
flowchart TD
  browser["Browser"] -->|"HTTPS, same origin"| ui
  subgraph project["One Google Cloud project per environment"]
    ui["Cloud Run frontend<br/>React and server proxy"] -->|"HTTPS and Google ID token"| api["Cloud Run backend<br/>FastAPI"]
    api -->|"Direct VPC egress"| subnet["Regional subnet"]
    subnet -->|"Private services access"| sql["Cloud SQL<br/>PostgreSQL, private IP"]
    api -->|"Object API"| bucket["Private application bucket"]
    api -->|"Read pinned version"| secrets["Secret Manager"]
    registry["Artifact Registry"] -.->|"Image digest"| ui
    registry -.->|"Image digest"| api
    ui -.-> logs["Cloud Logging and Monitoring"]
    api -.-> logs
    sql -.-> logs
  end
  logs -.-> oncall["Operations contact"]
  billing["Cloud Billing budget"] -.-> owner["Budget owner"]
```

1. Both services require authentication by default. Only the frontend may be opened to anonymous traffic after explicit review. The browser sends same-origin requests to a limited set of API routes on the frontend.
2. A server in the frontend container obtains a Google ID token for the backend URL. It strips caller-supplied service credentials and forwards requests only to the configured backend. Serving static React files alone cannot do this. The application must also authenticate users and enforce authorization in FastAPI.
3. Cloud Run checks the backend invoker grant. The initial design allows the managed HTTPS endpoint to be reachable while rejecting unauthorized callers. **IAM enforces this boundary.** Requiring internal ingress changes routing and needs an end-to-end test before adoption. See [ADR 0003](adr/0003-runtime-and-data-path.md).
4. The backend uses Direct VPC egress for private ranges and a Cloud SQL language connector configured for private IP and automatic IAM database authentication. The connector provides authenticated encryption. It needs a working network path and access to Google APIs. Only the backend needs VPC attachment.
5. Cloud Run pulls immutable images through its service agent. Application code accesses only the objects and secrets it needs. Telemetry and billing notifications have independent recipients and delivery tests.

## Repository layout

The implemented paths are `modules/artifact_registry/`, `modules/storage/`, `modules/secret_manager/`, `modules/network/`, `modules/cloud_sql/` and `modules/cloud_run/`. Each contains Terraform configuration, a README and a `tests/` directory. Add the following planned paths only when they have working contents.

```text
modules/
  observability/
environments/
  development/
  staging/
  production/
.github/workflows/       # Phase 5
demo/                    # Phase 7
  frontend/
  backend/
```

Each environment will be a thin root with `versions.tf`, `backend.tf`, `providers.tf`, `main.tf`, `variables.tf`, `outputs.tf` and its generated lock file. Store module tests in each module's `tests/` directory. Keep example inputs synthetic and suffix them with `.example`. Keep real values and backend files outside Git.

Use a single region for Cloud Run, the subnet, SQL, images and application storage unless a documented availability or residency requirement justifies a change. Keep code shared and configuration explicit. Defer a separate stack wrapper until repeated wiring causes measurable drift.

## Provisioning dependencies

```mermaid
flowchart TD
  operator["Operator bootstrap<br/>project and billing"] --> state["Dedicated GCS state bucket"]
  state --> root["Environment root"]
  operator --> trust["GitHub OIDC trust, Phase 5"]
  trust -.->|"Short-lived deploy identity"| root
  operator --> prerequisites["API enablement and service identities"]
  prerequisites --> network["Network, subnet and private services access"]
  root --> network
  operator --> identities["Runtime and migration accounts"]
  root --> images["Artifact Registry"]
  root --> objects["Application storage"]
  logbucket["Caller-managed access log bucket"] --> objects
  root --> secrets["Secret metadata"]
  network -->|"network_id after PSA"| db["Cloud SQL"]
  identities --> access["Resource grants and database login"]
  db --> access
  identities --> migration["Migration login and schema grants"]
  db --> migration
  objects --> access
  secrets --> access
  images --> build["Publish verified image digests"]
  build --> api["Backend Cloud Run service"]
  access --> api
  secrets --> writer["External writer adds a version"]
  writer --> api
  network -->|"Direct VPC egress"| api
  build --> ui["Frontend Cloud Run service"]
  api -->|"Service URL"| ui
  api --> invoke["Backend invoker grant"]
  identities --> invoke
  api --> metrics["Monitoring and log policies"]
  ui --> metrics
  db --> metrics
  operator --> budget["Project-scoped billing alerts"]
```

Arrows show prerequisites, including activities outside Terraform. The identity administrator provisions the accounts and the root selects them. The service URL arrow represents intended application wiring. The Cloud Run module currently accepts only secret references for environment variables. Phase 4 must resolve how to pass the backend URL and database identifiers. Runtime secret versions must also exist before a consuming revision starts. Grant invocation to the **frontend identity**, which can exist before its service. This avoids a circular service dependency. Verify the grant before allowing traffic. Keep billing and federation administration outside the application deployer's permissions.

| Owner | Inputs and policy | Outputs or contract |
| --- | --- | --- |
| Bootstrap operator | Dedicated project, billing approval, region, contacts | APIs, state bucket and access, initial deploy identity, later WIF trust |
| Environment root | Project, environment, region, resource names and policy | Selected identities, resource targets and service URLs. A separate [authorized operator](adr/0011-iam-ownership.md) manages privileged grants. |
| [`artifact_registry`](../modules/artifact_registry/README.md) | Project, region, repository ID and optional cleanup and encryption settings | `repository_uri` for a separate build step |
| [`storage`](../modules/storage/README.md) | Project, unique bucket name, region, separate access log destination and optional noncurrent retention | `bucket_name` for application data only |
| [`secret_manager`](../modules/secret_manager/README.md) | Project and distinct secret names. Automatic replication by default or explicit regions for user-managed replication | `secret_ids` maps names to unversioned IDs. An external writer supplies versions. |
| [`network`](../modules/network/README.md) | Project, VPC name, region, subnet CIDR, usable address budget and PSA CIDR | `subnet_id` for Direct VPC egress and `network_id` with an explicit connection dependency |
| [`cloud_sql`](../modules/cloud_sql/README.md) | Network with private services access ready, engine version, capacity, backup policy | `instance_connection_name` and `database_name` |
| [`cloud_run`](../modules/cloud_run/README.md), used twice | Role, image digest, identity, public access opt-in, scaling, backend network and secret references | `service_name` and `service_url` |
| `observability` | Service and database identifiers, thresholds and verified channels | Alert policy and dashboard identifiers |

Pass `module.network.network_id` to the SQL private network input as described in [ADR 0007](adr/0007-private-network-readiness.md). The output carries the dependency on the Service Networking connection. Allow time for IAM propagation. Deploy images in a separate release step before declaring a revision. Never build containers in a Terraform provisioner.

## Environment and bootstrap sequence

Use the [environment inventory and GCS bootstrap runbook](environment-bootstrap.md) to check the bucket owner, backend identity and provider target independently. The [offline mismatch rehearsal](environment-bootstrap.md#offline-mismatch-rehearsal) illustrates when to stop before initialization.

Choose a separate project, bucket and deployment identity per environment. Use the default CLI workspace and a stable `application` prefix inside each dedicated bucket. No state sharing. [ADR 0001](adr/0001-environment-isolation.md) explains isolation and [ADR 0002](adr/0002-state-bootstrap.md) defines the external bootstrap and recovery contract.

1. Before a future deployment, confirm billing ownership, allowed regions, quotas, retention, alerts and operator authorization. Enable the APIs needed by that phase. Core requires Service Usage, Cloud Storage, Artifact Registry, Secret Manager and IAM as applicable.
2. The bootstrap operator follows the [API ownership matrix](networking.md#api-ownership). Review the [address plan](networking.md#address-plan) for overlap, rollout headroom, service allocations and organization policies. Add IAM Credentials, Security Token Service, Logging, Monitoring and Billing Budget APIs when their consumers are introduced, in the appropriate administration or workload project.
3. Establish backend access independently of provider settings. Verify target project, bucket and identity before remote initialization. Do not connect to any backend for static validation.
4. Start with offline modules. Introduce development composition before promotion to staging and production. All environments consume reviewed module revisions and independently verified image digests. Do not copy state or plan files between them.

## Operational limits to test

- Size the database pool across workers and all live revisions. Test reconnects on startup, rollout overlap, transient VPC delays and database failover. See the [reviewed connection and address budget](phase-3-review.md#connection-and-address-budget).
- Verify recovery of Terraform state and PostgreSQL separately. Restoring one does not restore the other.
- Treat the frontend proxy as an exposed application boundary. Test token audience, route allowlisting and per-user authorization as described in the [security model](security.md).

Google Cloud documents [Direct VPC egress](https://cloud.google.com/run/docs/configuring/vpc-direct-vpc), [Cloud Run to Cloud SQL connectivity](https://cloud.google.com/sql/docs/postgres/connect-run) and [private services access](https://cloud.google.com/sql/docs/postgres/configure-private-services-access).
