# RoomSense database

[Engineering reference](../../README.md) · [SQLx migrations](../../../backend/migrations) · [Integration tests](../../../backend/tests/database.rs)

One internal PostgreSQL 17 database serves the Rust modular monolith. Eight schemas own 43 tables. SQLx migrations create the structure and seed the three desktop roles and four v1 measurement types. The server still starts independently of PostgreSQL. All ingestion, authentication, synchronization, scoring and maintenance workers described here are future work.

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

To exercise the migrations with Docker, run `cd backend && tests/database/run.sh` from the repository root. The script starts and removes its own PostgreSQL container. No production connection is required.
