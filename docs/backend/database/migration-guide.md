# SQLx migration guide

## Run the isolated suite

From the repository root with the pinned Rust toolchain, local Docker engine, POSIX shell and OpenSSL CLI available, run

```sh
cd backend
cargo fmt --check
cargo clippy --locked --all-targets -- -D warnings
cargo test --locked
tests/database/run.sh
```

The regular suite keeps the [database tests](integration-testing.md) opt-in. The [runner](../../../backend/tests/database/run.sh) starts a temporary `postgres:17` container on a random loopback port with a generated password. Each Tokio test creates a separate empty database from `template0` and applies the migrations with [SQLx Migrator](https://docs.rs/sqlx/0.8.6/sqlx/migrate/struct.Migrator.html). The catalog test compares checksums, timestamps and row versions before and after the second run. The script stops the disposable container on exit. Never aim fixtures, partition-drop tests or test credentials at a shared deployment. Neither the application `.env` nor `DATABASE_URL` supplies test connections.

## CLI and local database

The CLI is installed separately from the runtime dependency. These commands use the [SQLx 0.8.6 CLI](https://github.com/launchbadge/sqlx/blob/v0.8.6/sqlx-cli/README.md) with PostgreSQL support for local testing. The install below omits TLS. Use a transport and build appropriate to the protected deployment for remote operations. Work from `backend/` throughout.

```sh
cargo install sqlx-cli --version 0.8.6 --locked --no-default-features --features postgres
sqlx --version
```

For an independent, clean CLI exercise use a disposable Docker instance. The subshell keeps the local connection variables out of the parent shell. The repeated run should report no newly applied migrations.

```sh
(
  set -eu
  password=$(openssl rand -hex 24)
  db=$(docker run --rm -d -e POSTGRES_PASSWORD="$password" -p 127.0.0.1::5432 postgres:17)
  trap 'docker stop "$db" >/dev/null' EXIT
  port=$(docker port "$db" 5432/tcp | cut -d: -f2)
  until docker exec "$db" pg_isready -h 127.0.0.1 -U postgres >/dev/null; do sleep 1; done
  export DATABASE_URL="postgres://postgres:$password@127.0.0.1:$port/postgres"
  sqlx migrate run --no-dotenv --dry-run
  sqlx migrate run --no-dotenv
  sqlx migrate info --no-dotenv
  sqlx migrate run --no-dotenv
)
```

For a persistent developer database, explicitly set `DATABASE_URL` to the verified local database in the shell and use the same `sqlx migrate` commands. Check host, port, user and database without logging credentials. The migration role needs schema creation rights, access to the default history schema and permission to install `btree_gist`, or a DBA can preinstall that bundled extension in `public`. Use the standard PostgreSQL search path with a trusted, non-writable public schema for ordinary roles. Dates and partitioning assume UTC boundaries irrespective of session display.

## Add a forward migration

Run `sqlx migrate add --sequential add_example_column` only when starting the next change. With versions 0001–0014 present this creates `migrations/0015_add_example_column.sql`. Use a descriptive snake_case suffix and a strictly increasing version. Review concurrent branch changes for collisions before application. Use schema-qualified references and put constraints and access paths with the owning table. Update the [readiness query](../../../backend/src/infrastructure/database/readiness.sql) for any table or column changes. List columns in physical order with their PostgreSQL `pg_type.typname` names and a trailing `?` for nullable columns. The database tests check these definitions against a fresh installation. Rebuild the binary so its embedded manifest matches the target version. A different manifest will fail readiness, including an older binary after a migration. Coordinate migrations and cutover with a drain window.

| Version | Change |
|---|---|
| [0001](../../../backend/migrations/0001_create_domain_schemas.sql) | Schemas and btree_gist |
| [0002](../../../backend/migrations/0002_create_identity_tables.sql) | Identity and role seeds |
| [0003](../../../backend/migrations/0003_create_room_tables.sql) | Room directory and facilities |
| [0004](../../../backend/migrations/0004_create_device_tables.sql) | Registry, activity and assignment exclusion |
| [0005](../../../backend/migrations/0005_create_measurement_types.sql) | Channel catalog and v1 units |
| [0006](../../../backend/migrations/0006_create_telemetry_tables.sql) | Ledger, raw data, projections and history guards |
| [0007](../../../backend/migrations/0007_create_telemetry_partitions.sql) | Weekly UTC maintenance |
| [0008](../../../backend/migrations/0008_create_preference_tables.sql) | Teaching revisions, publication and comparisons |
| [0009](../../../backend/migrations/0009_create_decision_tables.sql) | Comfort and safety policy, runs and evidence |
| [0010](../../../backend/migrations/0010_create_alert_tables.sql) | Versioned incidents and acknowledgements |
| [0011](../../../backend/migrations/0011_create_availability_tables.sql) | Provider calendars, reservations and sync coverage |
| [0012](../../../backend/migrations/0012_create_aggregation_tables.sql) | Hourly and daily statistics |
| [0013](../../../backend/migrations/0013_require_visible_rule_and_channel.sql) | Require visible alert rule versions and channel definitions before checking room scope and physical bounds |
| [0014](../../../backend/migrations/0014_index_outstanding_resets.sql) | Index unclaimed reset tokens by owner for transactional invalidation. Schedule the index build during a write drain. No column or history changes. |

Migration 0013 replaces two trigger functions in place. Insert a rule version or measurement type in an earlier statement before referencing it. Both statements can share one transaction. The new checks apply to subsequent writes. When upgrading an existing schema, inspect previous incidents against their version's room and compare valid readings with the bounds applicable at ingestion. The migration leaves historical data intact.

## Failures, rollout and recovery

1. Validate both a clean install and an upgrade from a protected copy of the previous release. Run the tests and review locking and space requirements. Use additive changes first, deploy compatible readers and writers, backfill in bounded batches and remove obsolete fields in a later release.
2. Take a protected backup and rehearse a restore into a different isolated database. For example, use `pg_dump -Fc` and `pg_restore --exit-on-error` with explicitly selected source and empty target. Include ownership, grants, extension availability and recovery objectives in the deployment plan. Keep an off-device copy and validate restored history and sample queries. See [PostgreSQL backup options](https://www.postgresql.org/docs/17/backup.html).
3. Serialize release migrations using the deployment lock and one migration owner on the private network. Keep SQLx locking enabled. Use the reviewed migration directory and explicit target. Inspect `migrate info`, provision [future weeks](partitioning-and-retention.md) and check health before enabling writes.
4. On failure stop rollout and inspect the first PostgreSQL error, permissions, extension, storage, lock waits and SQLx status. Each supplied file uses SQLx transactional execution. Earlier successful versions remain installed. Correct environmental causes and rerun. SQLx validates checksums. Never modify, remove or renumber applied files, edit history to force success or ignore missing migrations. Restore the original released file on drift. Deliver schema corrections as new versions.
5. The supplied files are forward-only. Rolling back an image leaves the database unchanged. Prefer a compatible application rollback or a tested corrective migration. For irreversible corruption, stop writers and restore under the recovery plan with an explicit data-loss assessment. Do not run migration experiments on the Pi.
