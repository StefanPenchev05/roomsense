# Integration testing · Lesson 25

Run the same four quality gates as the [backend verification workflow](../../../.github/workflows/backend.yml) from the repository root.

```sh
cd backend
export SQLX_OFFLINE=true
cargo fmt --check
cargo clippy --locked --all-targets -- -D warnings
cargo test --locked
tests/database/run.sh
```

The [pinned Rust toolchain](../../../backend/rust-toolchain.toml) supplies rustfmt and Clippy. The PostgreSQL runner requires a local Docker engine, POSIX shell and OpenSSL CLI. SQLX_OFFLINE controls compile-time query preparation. It does not disable real network traffic from SQLx runtime tests.

## Isolation and cleanup

The ordinary Cargo suite exercises pure domain checks, configuration, routers and shutdown without a running PostgreSQL instance. The database target is explicitly opt-in. The [runner](../../../backend/tests/database/run.sh) creates a disposable `postgres:17` container, publishes a random loopback port and generates a one-run password. It waits for TCP readiness, exports test-only connection settings and runs the ignored tests in the database target. An exit trap stops the auto-removed container even on test failure.

[Fresh database setup](../../../backend/tests/database.rs) constructs a connection with an explicit loopback address, verifies PostgreSQL major version 17, creates a new database from `template0` for each scenario and runs the SQLx migrator. [Runtime settings](../../../backend/tests/database/runtime.rs) build the application configuration from that same generated port and password. No test needs project database credentials. Do not supply production settings to these helpers. Privileged fixture operations such as terminating a test backend, altering migration history or dropping a synthetic partition belong only inside these isolated databases.

## What the tests cover

| Test source | Failure or property exercised |
|---|---|
| [database.rs](../../../backend/tests/database.rs) and [catalog.sql](../../../backend/tests/database/catalog.sql) | Empty installation, repeated migrator checksum and row-version stability, domain objects and rollback after partial writes |
| [registry.sql](../../../backend/tests/database/registry.sql), [telemetry.sql](../../../backend/tests/database/telemetry.sql), [decisions.sql](../../../backend/tests/database/decisions.sql), [events.sql](../../../backend/tests/database/events.sql) | Constraints, deployment overlap, partition retirement, historic room association, publication guards, AHP pairs, score bounds and external reservations |
| [runtime.rs](../../../backend/tests/database/runtime.rs) | Pool exhaustion, killed session replacement, closure, missing database recovery, checksum drift, missing and additional versions, missing tables, renamed columns, incorrect partition bounds and live/ready separation |
| [repositories.rs](../../../backend/tests/database/repositories.rs) | Service wiring, reconstruction, atomic registration and reset, stale moves, profile ownership and selection races |
| [telemetry.rs](../../../backend/tests/database/telemetry.rs) | Concurrent claims on both unique indexes, digest conflict, late and future observations, fallback clock, missing channel FK, missing partition and deployment changes |
| [decision.rs](../../../backend/tests/database/decision.rs) | All-or-nothing snapshot and result persistence, including failure in the last criterion batch |
| [read_models.rs](../../../backend/tests/database/read_models.rs) | Unknown capacity, per-user acknowledgement, unsynchronized calendars and half-open reservations |
| [isolation.rs](../../../backend/tests/database/isolation.rs) | Snapshot visibility, actual 40001 and 40P01 errors and reusable connections after rollback |
| [http_api.rs](../../../backend/tests/http_api.rs) and [shutdown.rs](../../../backend/tests/shutdown.rs) | Public status mappings, redacted invalid configuration, independent liveness, graceful signals and pool shutdown |

The integration fixtures are synthetic. Database errors are checked by category or SQLSTATE so an unrelated failure cannot satisfy a negative assertion. The tests use a privileged ephemeral role. Verify deployment grants, TLS trust, restore procedures and mixed workload performance separately. A green local run does not establish Pi capacity or hosted CI status.
