# Architecture decision records

Accepted decisions describe the intended design. Acceptance does not imply a deployed control. The [roadmap](../../ROADMAP.md) tracks implementation and evidence separately.

| Record | Decision | Status |
| --- | --- | --- |
| [0001](0001-environment-isolation.md) | Separate projects and Terraform roots | Accepted for design |
| [0002](0002-state-bootstrap.md) | Externally bootstrap versioned GCS state | Accepted for design |
| [0003](0003-runtime-and-data-path.md) | Authenticate service calls and use private database networking | Accepted for design |
| [0004](0004-keyless-delivery.md) | Use short-lived identities for operators and GitHub Actions | Accepted for design |
| [0005](0005-application-storage.md) | Separate application objects and access logs | Accepted for the storage module |
| [0006](0006-secret-containers.md) | Separate secret containers from version management | Accepted for the Secret Manager module |
| [0007](0007-private-network-readiness.md) | Order private SQL creation through the network output | Accepted for design |
| [0008](0008-private-services-egress.md) | Restrict private services egress and sample subnet flow logs | Accepted for the network module |
| [0009](0009-private-postgresql.md) | Protect private PostgreSQL and limit statement logging | Accepted for the Cloud SQL module |
| [0010](0010-cloud-run-invocation.md) | Authenticate Cloud Run by default and isolate backend networking | Accepted for the Cloud Run module |
| [0011](0011-iam-ownership.md) | Separate policy ownership from runtime resources | Accepted for IAM contracts |
| [0012](0012-runtime-configuration.md) | Pass application identifiers through typed Cloud Run inputs | Accepted for Cloud Run integration |

Add a numbered record for a material change. Include context, alternatives, consequences and a verification method. Link a replacement from the superseded record to preserve history.
