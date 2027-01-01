# SQLx integration · Lesson 21

The backend uses SQLx 0.8.6 with Tokio, PostgreSQL, rustls, migrations, macros, chrono, UUID and JSON support. [Cargo.toml](../../../backend/Cargo.toml) selects the features and [Cargo.lock](../../../backend/Cargo.lock) fixes the dependency graph. SQLx performs asynchronous protocol I/O. There is no ORM or second database.

## From SQL to a domain result

1. [PgUsers::by_email](../../../backend/src/domains/identity/postgres.rs) binds the email to `$1`. The matching `lower(email)` expression can use the case-insensitive unique index. Values stay separate from the SQL syntax.
2. PostgreSQL parses, binds and executes through the [extended query protocol](https://www.postgresql.org/docs/17/protocol-overview.html). SQLx can reuse prepared statements on an individual connection. Different sessions can have different caches.
3. `query_as::<_, UserRow>` decodes the selected columns by name with `FromRow`. The SELECT excludes the password verifier. `TryFrom<UserRow>` checks the lifecycle status and reconstructs `AccountDetails` and `User`. Invalid persisted fields become an internal error. A missing lookup returns `None`.
4. [Accounts::find](../../../backend/src/domains/identity/application.rs) returns the domain result. The authenticated [HTTP API](../identity/api-contracts.md) maps current grants and profile fields through explicit response DTOs. The current [health handler](../../../backend/src/api/health.rs) returns only a status or the existing error envelope.

UUIDs and UTC instants are typed in Rust. BYTEA digests use bytes. An optional measurement number is decoded together with its quality. The [telemetry adapter](../../../backend/src/domains/telemetry/postgres.rs) binds arrays into `unnest` and a data-modifying CTE. The [recommendation adapter](../../../backend/src/domains/decision/postgres.rs) uses `QueryBuilder::push_values` and `push_bind`. Variable batch shapes use `persistent(false)` to avoid filling each session’s cache with different statement lengths. The deployment’s 50-room workload fits a single result batch. Bound unusually large future batches before reaching PostgreSQL parameter limits.

## Validation and offline builds

The adapters use typed `query_as`, `query_scalar` and bound `query` calls. Rust checks the output model and bindable types. SQL syntax, returned column names and database type compatibility are verified by the [PostgreSQL tests](integration-testing.md). Dynamic SQL still needs execution coverage.

SQLx [query macros and offline mode](https://docs.rs/sqlx/0.8.6/sqlx/macro.query.html) can check fixed queries at compile time. They require a matching database during preparation or checked-in `.sqlx` metadata. The current code avoids that build dependency and the need to refresh metadata for each schema change. There are no `query!` or `query_as!` macros. If fixed queries later move to these macros, prepare against an isolated migrated instance from `backend/`, commit the generated metadata and run `cargo sqlx prepare --check` in CI. The existing `sqlx::migrate!` macro embeds local files independently of query metadata. [build.rs](../../../backend/build.rs) tracks directory changes so a new migration triggers recompilation.

## Errors and privacy

[Infrastructure translation](../../../backend/src/infrastructure/database/errors.rs) discards raw driver messages. [PersistenceError](../../../backend/src/application.rs) carries a stable category. [ApiError](../../../backend/src/api/error.rs) retains the existing HTTP contract.

| Condition | Application result | HTTP mapping |
|---|---|---:|
| Required row absent | NotFound | 404 |
| Unique or exclusion conflict | Conflict | 409 |
| Invalid shape, range or reference | InvalidInput or InvalidReference | 400 |
| Deadlock or serialization abort | Retryable | 503 |
| Broken or closed connection, acquisition or statement timeout | Unavailable | 503 |
| Missing schema, migration mismatch or unroutable raw week | Incompatible | 503 |
| Unrecognized driver or mapping failure | Internal | 500 |

Readiness maps every failed dependency probe to 503. Duplicate telemetry with an identical digest is a successful `Receipt::Duplicate`. A conflicting digest returns Conflict. Log operation names, metrics and categories, never URLs, parameters, digests or raw PostgreSQL diagnostics. The [tracing setup](../../../backend/src/observability/tracing.rs) filters SQLx targets and the pool disables statement logging.
