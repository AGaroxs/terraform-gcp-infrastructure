# 0011. Separate policy ownership from runtime resources

**Accepted for the [Phase 3 identity contracts](../iam.md) · [Issue #20](https://github.com/AGaroxs/terraform-gcp-infrastructure/issues/20)**

## Context

The frontend needs the backend URL and invocation permission. The backend needs access to selected data before startup. Giving the routine deployer project policy write access would let it expand its own privileges.

## Decision

Create distinct identities before attaching them. Future environment roots select accounts and resource IDs. A separately authorized operator owns privileged IAM changes, including conditional project grants. Keep federation, state bootstrap and billing under separate control. Use additive member grants and avoid authoritative policy replacement.

Model the grant shapes in a [synthetic test fixture](../../tests/iam/README.md). Keep workload modules independent of account creation and policy writes. Binding a pre-existing frontend account to the backend avoids a dependency on the frontend service itself.

## Consequences and verification

A generic role map would allow unintended principals and roles. The fixture instead fixes the resource inventory, restricts invocation to the frontend and allows only selected backend data access. Each root must repeat the identity and scope checks against its actual inventory. Review grant drift, policy inheritance and propagation separately. Mocked plans verify proposed bindings only. Follow the [access matrix](../iam.md#access-matrix) for live denial checks.
