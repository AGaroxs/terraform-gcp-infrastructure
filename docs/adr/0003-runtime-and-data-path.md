# 0003. Authenticate Cloud Run calls and keep PostgreSQL on private IP

**Accepted for design · Phase 1**

## Context

A browser cannot hold a service account credential. A public frontend needs an explicit trust boundary for calling the API. PostgreSQL must remain unreachable from the public internet.

## Decision

Serve React and a constrained same-origin reverse proxy in one Cloud Run frontend. Give its identity invocation permission on the backend service alone. Obtain a short-lived Google ID token with the backend service URL as audience. Keep the Cloud Run invoker check enabled for the backend. Preserve end-user authentication separately.

Allow the managed backend endpoint to accept network requests, with IAM enforced. Attach the backend to the regional subnet using Direct VPC egress for private ranges. Reserve a separate non-overlapping address block for private services access. Use Cloud SQL for PostgreSQL with public IPv4 disabled, a private-IP language connector, automatic IAM authentication and narrowly granted database privileges.

## Alternatives and consequences

A browser calling an anonymous backend increases the exposed application surface. A static-only frontend would require a different identity model. Internal Cloud Run ingress is possible but requires additional routing so traffic qualifies as internal. A Serverless VPC Access connector adds capacity management. Direct egress consumes subnet addresses during scaling and deployments. The proxy adds latency and must prevent arbitrary request forwarding.

## Verification

Test anonymous and wrong-audience rejection, valid service invocation, user-level denial, blocked proxy destinations and TLS database connectivity through the private path. Verify that the database has no public IP. Exercise startup retries and concurrent revisions under load.

References include [service authentication](https://cloud.google.com/run/docs/authenticating/service-to-service), [ingress rules](https://cloud.google.com/run/docs/securing/ingress), [Cloud SQL connectors](https://cloud.google.com/sql/docs/postgres/connect-connectors) and [IAM database authentication](https://cloud.google.com/sql/docs/postgres/iam-authentication).
