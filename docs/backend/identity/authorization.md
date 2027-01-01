# Authorization and account management

[Identity index](README.md) · [API](api-contracts.md)

## Role decisions

The keys come from [migration 0002](../../../backend/migrations/0002_create_identity_tables.sql) and [Flutter AppRole](../../../desktop/lib/features/users/domain/access.dart). Public registration follows the [simulated viewer workflow](../../../desktop/lib/features/users/infrastructure/simulated_authentication.dart). Teacher and student describe users of RoomSense. They are not additional credential classes. The backend enforces a small static policy for this milestone. Editing arbitrary permission sets in the simulation has no effect on server permissions.

| Operation | Viewer | Operator | Administrator |
|---|---|---|---|
| Read or edit account, manage sessions, change password | Own | Own | Own |
| Personal preferences policy for future consumers | Own | Own | Own |
| Deactivate a device and revoke its credentials | Denied | Allowed | Allowed |
| List, issue, rotate or explicitly revoke credentials | Denied | Denied | Allowed |
| Read directory and account details | Denied | Denied | Allowed |
| Assign role or change status | Denied | Denied | Other accounts only |

[Account::allows](../../../backend/src/domains/identity/domain.rs) requires an active user with at least one recognized grant. Unknown persisted role keys fail closed. Multiple known grants combine additively. The administrative replacement operation selects exactly one key. No role implies cross-user access to self-service operations.

```mermaid
flowchart TD
    Start[Bearer lookup] --> Live{Active session and account?}
    Live -->|No| Reject[401]
    Live -->|Yes| Grants{Current role permits operation?}
    Grants -->|No| Deny[403]
    Grants -->|Yes| Scope{Self or allowed target?}
    Scope -->|No| Hide[403 or owner-scoped 404]
    Scope -->|Yes| Mode{Mutation?}
    Mode -->|No| Read[Read allowed data]
    Mode -->|Yes| Check[Lock accounts and recheck session and permission]
    Check -->|Still allowed| Write[Commit scoped change]
    Check -->|Stale| Abort[Rollback]
```

`Principal::require` checks application permissions. [Management](../../../backend/src/domains/identity/application/management.rs) derives the actor from the authenticated session. [PgUsers](../../../backend/src/domains/identity/postgres/management.rs) binds the owner in SQL. A foreign session looks absent. A self-demotion or self-disable is forbidden, even with multiple administrators. Two administrators changing each other serialize on the same ordered pair of user locks. A demoted actor fails the fresh grant check. See [OWASP authorization guidance](https://cheatsheetseries.owasp.org/cheatsheets/Authorization_Cheat_Sheet.html).

## Initial approval and bootstrap

Production registration creates a pending viewer. Development and test create active viewers. This proposed production approval gate limits access while email verification is undecided. Pending and disabled users cannot log in. Activation is an administrative decision and does not populate `email_verified_at`. Require independent confirmation of the applicant's identity and the exact supervised registration UUID. An unverified address alone is unsafe evidence.

For the first administrator, use a fresh supervised production-mode registration over a restricted, verified HTTPS connection. Keep the applicant's password private. Review the intended database, pending UUID and role using a separate authorized maintenance account. In an interactive `psql` session started from `backend/` on the verified database, supply the confirmed UUID in place of the placeholder.

```sql
\set ON_ERROR_STOP on
BEGIN;
SET LOCAL roomsense.bootstrap_user = '<verified-registration-uuid>';
\i ops/bootstrap-administrator.sql
COMMIT;
```

[The operator script](../../../backend/ops/bootstrap-administrator.sql) locks users and memberships and refuses any existing administrator grant or a target other than a pending viewer. It activates the target, replaces the role, invalidates existing sessions and links, and reports the UUID. It creates no login password. On failure roll back and investigate. Record this operation in the administrative audit trail. Keep ownership and table-lock privileges separate from the runtime database role. For subsequent accounts use the protected administrator endpoints. Establish a second named administrator and a reviewed recovery procedure before depending on the service.

## Profile and lifecycle

`PATCH /account/me` requires both name fields. Rejected extra fields include email, verification, status, role, owner and verifier. Changing login email requires separate proof and is deferred. `POST /account/password/change` verifies the current secret, rejects the same password and applies the configured policy. The conditional update preserves only the caller's session and deletes outstanding reset links. Use [recovery](password-reset.md) to invalidate every session. Disabling an account also revokes all sessions and links. Reactivating does not resurrect them.

The next request sees new grants. Existing sessions can gain newly assigned permissions. For sensitive promotions, disable the account to revoke prior sessions, validate the person's identity, replace the role, then reactivate. Stronger step-up authentication and MFA remain open policy decisions.
