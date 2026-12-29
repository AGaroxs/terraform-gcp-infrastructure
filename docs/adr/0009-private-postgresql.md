# 0009. Protect private PostgreSQL and limit statement logging

**Accepted for the [Cloud SQL module](../../modules/cloud_sql/README.md) · Phase 3 · [Issue #18](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/18)**

## Context and decision

The [private network contract](0007-private-network-readiness.md) orders instance creation. Require connectors, trusted client certificates and private addressing. Enable IAM database authentication. Separate database grants and migrations from infrastructure state.

Select [Enterprise](https://docs.cloud.google.com/sql/docs/postgres/editions-intro) explicitly for dedicated custom tiers. Use zonal capacity as a starting point to control cost. Require the root to assess regional failover separately. HA does not recover accidental writes. Keep automated backups everywhere and require production PITR, seven or more backups and deletion guards. Review the [provider settings](https://raw.githubusercontent.com/hashicorp/terraform-provider-google/v8.12.0/website/docs/r/sql_database_instance.html.markdown) before changing versions.

## Logging exceptions and consequences

The module maintainers own the two instance-local Checkov exceptions below. Review both by **2027-03-31** or before first deployment, whichever comes first.

- `CKV_GCP_111` requests statement logging. SQL text can contain private application data.
- `CKV_GCP_145` requests DDL or modification logging. Even DDL can contain passwords, as the [Cloud SQL flag reference](https://docs.cloud.google.com/sql/docs/postgres/flags) warns.

Keep `log_statement=none` and duration-based statement capture disabled. Log timing, connections and operational events. Duration and temporary file logs can increase ingestion costs. Error logs can still expose failed statements. Parameterize queries, prohibit secrets in SQL text, restrict readers and test redaction. The pgAudit flag prepares the instance. A database administrator must install the extension and configure any approved audit classes separately.

## Verification

The [protected_defaults test](../../modules/cloud_sql/tests/cloud_sql.tftest.hcl) requires statement logging to remain off, validates private access and checks both resources' protection. Review Checkov skips on each change. In an authorized sandbox verify connector access and denied paths, inspect logs with synthetic markers and complete the [restore checks](../../modules/cloud_sql/README.md#operator-responsibilities).
