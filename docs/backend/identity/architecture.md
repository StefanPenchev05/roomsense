# Architecture and consistency

[Identity index](README.md) · [Database architecture](../database/architecture.md)

An email identifies a possible account. The password proves knowledge of a credential. The server issues a session representing that authentication. A later request proves possession of a bearer token. Only then can authorization decide whether the resulting principal may act on a particular resource. A UUID locates a row and grants no authority.

## Runtime composition

`AppState::new` opens the existing lazy database pool. [Services::new](../../../backend/src/services.rs) passes clones of that handle to SQLx adapters. All routes share the same password semaphore, rate windows and session store. No handler constructs a pool. The absence of database services yields a typed unavailable error.

```mermaid
flowchart LR
    Client[Flutter] --> HTTP[Axum router]
    HTTP --> Human[AuthenticatedUser]
    HTTP --> Public[Public auth handlers]
    Human --> Identity[Identity]
    Public --> Identity
    Human --> Devices[DeviceAccess administration]
    Future[Future gateway] -.-> Node[AuthenticatedDevice]
    Node --> Devices
    Identity --> Users[PgUsers]
    Identity --> Passwords[ArgonPasswords]
    Identity --> Mail[ResetEmail]
    Identity --> Tokens[OpaqueTokens]
    Devices --> Tokens
    Devices --> Registry[PgCredentials]
    Users --> DB[(Shared PostgreSQL pool)]
    Registry --> DB
```

## Dependency direction

Arrows below mean source dependencies. The domain owns identities, life cycles and permission decisions. [Identity application ports](../../../backend/src/domains/identity/application.rs) and [device ports](../../../backend/src/domains/devices/application.rs) declare the work their callers need. Generic parameters and Rust futures allow the service to use these contracts without selecting a driver. The composition root supplies concrete implementations. Axum owns serialization. It cannot grant permissions by accepting extra fields.

```mermaid
flowchart TD
    Root[Services] --> Adapter[SQLx, crypto and mail adapters]
    Root --> App[Application use cases]
    Api[Axum DTOs and extractors] --> App
    App --> Ports[Repository and credential traits]
    Adapter --> Ports
    Ports --> Model[Domain entities and policies]
    App --> Model
    Devices[Device Management] --> Grants[Identity principal and permission API]
```

- [User, Account and Principal](../../../backend/src/domains/identity/domain.rs) contain no plaintext password. `LoginRecord` keeps the verifier separate for authentication only. `Session::active_at` enforces an exclusive end. The device domain owns [Credential and DevicePrincipal](../../../backend/src/domains/devices/domain.rs).
- `UserRepository` keeps registration, lookup and reset consumption. `Sessions` adds credential lookup, login commit, bearer lookup, owner-scoped list and revocation, and cleanup. `Management` adds profile, password and administrative transactions. `Recovery` handles issue and preflight. `CredentialRepository` is separate from placements. The lower-level `Accounts` facade remains for trusted persistence callers and repository tests. Never bind its precomputed verifier or digest arguments to client input.
- The [shared application module](../../../backend/src/application.rs) owns `Tokens`, `Purpose` and safe error categories. [ArgonPasswords and OpaqueTokens](../../../backend/src/infrastructure/security.rs) choose algorithms. [Mail](../../../backend/src/infrastructure/email.rs) implements `ResetEmail`. The other six business domains gain no credential ownership.

## Identity relationships

```mermaid
erDiagram
    USERS ||--o{ USER_ROLES : has
    ROLES ||--o{ USER_ROLES : grants
    USERS ||--o{ SESSIONS : owns
    USERS ||--o{ PASSWORD_RESET_TOKENS : recovers
    DEVICES ||--o{ DEVICE_CREDENTIALS : authenticates
    DEVICES ||--o{ DEVICE_ASSIGNMENTS : deployed
```

The existing [identity](../../../backend/migrations/0002_create_identity_tables.sql) and [device](../../../backend/migrations/0004_create_device_tables.sql) schemas already have unique digest indexes. [0014](../../../backend/migrations/0014_index_outstanding_resets.sql) adds a partial owner index for invalidating outstanding links without scanning all accounts. No table layout changed. See the [dictionary](../database/data-dictionary.md) and [physical relationships](../database/entity-relationship-diagram.md).

## What a transaction guarantees

Use PostgreSQL Read Committed. Each statement gets a fresh snapshot. A prior read does not reserve anything. [PgUsers::start and lock_actor](../../../backend/src/domains/identity/postgres/sessions.rs) coordinate writers by locking account rows first, in UUID order for two accounts. A fresh query after waiting checks the actor's current grant, status, session, expiry and revocation. Protected reads use the authentication snapshot. A request already authorized can finish while a later request revokes access.

| Operation | Serialization point and outcome |
|---|---|
| Register | Unique lowercased email arbitrates races. Insert account and grant together or roll both back. |
| Login | Hash outside SQL. Lock active owner with the verified PHC as a condition, then upgrade, evict and insert. A concurrent password replacement prevents issuance from stale proof. |
| Change password | Verify and hash first. Recheck session and old verifier under lock. Replace password, remove unused links and revoke other sessions together. |
| Reset | Lock owner, claim token with a conditional update and revoke all sessions in the same commit. A failed last write restores the unused link. |
| Change grants or status | Lock actor and target, authorize again, replace grants or set status. Disable also revokes sessions and outstanding links. |
| Issue or revoke a device credential | Lock human actor then active registry row. Rotation invalidates predecessors before insert. A failed insert leaves the predecessor usable. |

[SQLx transactions](https://docs.rs/sqlx/0.8.6/sqlx/struct.Transaction.html) roll back on drop before commit. No expensive password calculation or mail operation holds database locks. Connection loss during commit or an HTTP timeout can leave the outcome unknown. Check state before retrying an administrative write. If a one-time credential response is lost, rotate again. SQLSTATE translation discards bound values and distinguishes conflicts, missing rows, retryable failures and outages. See [PostgreSQL row locks](https://www.postgresql.org/docs/17/explicit-locking.html) and [isolation tests](../../../backend/tests/database/isolation.rs).
