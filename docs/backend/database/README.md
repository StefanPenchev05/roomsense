# RoomSense database

[Engineering reference](../../README.md) · [SQLx migrations](../../../backend/migrations) · [Integration tests](../../../backend/tests/database.rs)

One internal PostgreSQL 17 database serves the Rust modular monolith. Eight schemas own 43 tables. SQLx migrations create the structure and seed the three desktop roles and four v1 measurement types. The server now shares one connection pool across the domain adapters. Production startup requires database configuration and readiness checks the live schema. Deployment applies migrations separately. [Identity and Access](../identity/README.md) uses this pool for authentication and expired credential cleanup. MQTT transport, provider synchronization, scoring and partition maintenance remain future work.

| Task | Reference |
|---|---|
| Understand the domain boundaries and workload | [Architecture](architecture.md) |
| Trace ownership, versions and foreign keys | [Entity relationships](entity-relationship-diagram.md) |
| Check a column, default, null or constraint | [Data dictionary](data-dictionary.md) |
| Review access paths and write costs | [Indexing strategy](indexing-strategy.md) |
| Implement the envelope transaction and projections | [Telemetry storage](telemetry-storage.md) |
| Provision weeks and estimate storage | [Partitioning and retention](partitioning-and-retention.md) |
| Apply a release or run isolated tests | [Migration guide](migration-guide.md) |
| Review privileges, invariants and archival | [Integrity and security](integrity-and-security.md) |
| Identify decisions still requiring approval | [Architectural decisions](architectural-decisions.md) |

## Production persistence milestones

| Lesson | Implementation guide |
|---|---|
| 19 · PostgreSQL fundamentals | [Architecture](architecture.md), [relations](entity-relationship-diagram.md) and [access paths](indexing-strategy.md) |
| 20 · Connections | [Connection pooling](connection-pooling.md) |
| 21 · Driver and typed mapping | [SQLx integration](sqlx-integration.md) |
| 22 · Schema evolution | [Migration guide](migration-guide.md) and [partition maintenance](partitioning-and-retention.md) |
| 23 · Domain ownership | [Repository architecture](repository-architecture.md) |
| 24 · Atomic operations | [Transactions and isolation](transactions-and-isolation.md) |
| 25 · Verification | [Integration testing](integration-testing.md) |
| 26 · Operations | [Database lifecycle](database-lifecycle.md) |

To exercise the migrations with Docker, run `cd backend && tests/database/run.sh` from the repository root. The script starts and removes its own PostgreSQL container. No production connection is required.
