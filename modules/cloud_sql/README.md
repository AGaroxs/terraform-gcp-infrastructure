# Private Cloud SQL for PostgreSQL

This child module manages one Enterprise instance and one application database. The caller owns provider configuration, identity, API enablement and environment policy. See [ADR 0009](../../docs/adr/0009-private-postgresql.md).

## Example

Use these synthetic module calls from a repository-level test caller. For other locations adjust both source paths. Pass the output directly to preserve the [Service Networking dependency](../../docs/adr/0007-private-network-readiness.md). A correctly formatted string alone cannot prove readiness.

```hcl
module "network" {
  source                = "./modules/network"
  project_id            = "example-dev-123456"
  network_name          = "app-dev"
  region                = "us-central1"
  subnet_cidr           = "10.40.0.0/25"
  required_subnet_ips   = 112
  private_services_cidr = "10.41.0.0/16"
}

module "cloud_sql" {
  source          = "./modules/cloud_sql"
  project_id      = "example-dev-123456"
  region          = "us-central1"
  environment     = "development"
  instance_name   = "app-dev"
  database_name   = "app"
  private_network = module.network.network_id
}
```

## Contract

Required strings reject null. Null optional values use their defaults.

| Input | Constraint or default |
| --- | --- |
| `project_id`, `region` | Workload project ID (6–30 characters) and single region shared with the backend subnet |
| `environment` | `development`, `staging` or `production`. The root must bind this to the actual environment. |
| `private_network` | Same-project VPC ID from `module.network.network_id` |
| `instance_name` | Unique 1–63 character lowercase name with digits and hyphens, starting with a letter and ending with a letter or digit |
| `database_name` | 1–63 lowercase letters, digits or underscores starting with a letter. Avoid system names. |
| `database_version` | `POSTGRES_18` by default or `POSTGRES_17`. Review upgrades separately. |
| `tier` | `db-custom-1-3840` by default or `db-custom-2-7680` |
| `availability_type` | `ZONAL` by default or `REGIONAL` for high availability |
| `recovery` | Optional object. `deletion_protection` and `point_in_time_recovery` default to true. `retained_backups` defaults to 7 daily backups (integer 1–365). |

Daily backups are mandatory. Production requires both protections and at least seven backups. Regional instances require PITR. Transaction logs cover up to seven days, capped at the backup count in days. The two string outputs are `instance_connection_name` for connectors and `database_name` for the application and migration runner.

## Operator responsibilities

- Enable `sqladmin.googleapis.com` and complete the [network prerequisites](../../docs/networking.md). Give the deployment identity only the required instance and database create, get and update permissions, operation polling and network use access. Reserve deletion permissions for authorized retirement. Check [Cloud SQL permissions](https://docs.cloud.google.com/sql/docs/postgres/iam-permissions) before deployment.
- Configure the backend and migration runner with the `cloud-sql-client` tag, private IP and [automatic IAM authentication](https://docs.cloud.google.com/sql/docs/postgres/iam-authentication) on the language connector. Allow TCP 3307 to the instance and HTTPS to the Admin API. Public IPv4 and direct connections are disabled.
- The identity owner supplies distinct IAM database users and scoped `roles/cloudsql.client` and `roles/cloudsql.instanceUser` grants. The database administrator restricts PUBLIC privileges and grants schema DDL to the migration role only. Grant the backend only required database CONNECT, schema USAGE, table and sequence privileges, including defaults for future objects. This module manages no users, passwords, secret versions or grants.
- Budget continuous compute, HA standby, disk growth, backup storage, transaction logs and logging volume. Check the [cost worksheet](../../docs/cost-estimation.md). Keep peak simultaneous revisions × instances per revision × workers × pool size (including overflow), plus migration and administrative headroom, below the measured `max_connections`. Load-test reconnects and pool exhaustion.
- Protection covers Terraform instance deletion, Cloud SQL instance deletion and Terraform database deletion. Database permissions must also prevent direct drops. For approved nonproduction retirement, verify a recoverable backup, record the protection change in state separately, then retire the database before the instance and network. Production retirement requires a separate reviewed policy change. Never relabel production to bypass protection.
- Before launch, restore a backup and recover to a selected timestamp in isolated authorized targets. Verify synthetic records on either side of that time, database grants, private connectivity, denial of direct connections and application recovery. Measure data loss and elapsed recovery time against agreed objectives.

## Local verification

Follow [repository validation](../../AGENTS.md#validation-once-terraform-exists) for `modules/cloud_sql`. The [suite](tests/cloud_sql.tftest.hcl) passed 21 mocked plans including 18 rejected configurations. A separate mocked caller passed the example. In its `terraform graph -type=plan` output, follow the instance through `var.private_network` to `module.network.output.network_id` and then `google_service_networking_connection.private_services`.

Checkov 3.4.15 passed 24 instance checks with two [documented exceptions](../../docs/adr/0009-private-postgresql.md). It checks the default engine and provides no separate application database coverage. Tests check database wiring and deletion policy. Local checks cannot verify regional capacity, effective access, log contents or recovery.
