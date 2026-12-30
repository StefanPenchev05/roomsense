# Database readiness and lifecycle · Lesson 26

[main.rs](../../../backend/src/main.rs) loads configuration, installs tracing, creates [AppState](../../../backend/src/state.rs) and probes the shared PostgreSQL pool before binding the listener. Invalid required configuration exits unsuccessfully with a sanitized error. Once configuration is valid, an unavailable or incompatible dependency starts the HTTP process in a live, unready state. Development and test may explicitly operate without a database URL. A process started without a pool needs a restart with configuration to gain one.

```mermaid
flowchart TD
    Config["AppConfig::load"] --> Valid{"Valid settings?"}
    Valid -->|No| Exit["Exit with sanitized error"]
    Valid -->|Yes| Init["AppState::new and Services::new"]
    Init --> Probe["Bounded database probe"]
    Probe --> Start["Bind listener and start worker"]
    Start --> Live["GET /api/v1/health/live"]
    Start --> Ready["GET /api/v1/health/ready"]
    Ready --> Check{"Writable PostgreSQL 17 and compatible schema?"}
    Check -->|Yes| OK["200 OK"]
    Check -->|No| Fail["503 SERVICE_UNAVAILABLE"]
    Start --> Stop["Cancellation signal"]
    Stop --> Drain["Drain HTTP requests and worker"]
    Drain --> Close["Close shared pool"]
```

## Probe semantics

The existing [health router](../../../backend/src/api/health.rs) keeps `GET /api/v1/health/live` independent. It returns `{"status":"ok"}` while the process can respond. PostgreSQL outages should not cause a liveness restart loop.

`GET /api/v1/health/ready` performs a fresh dependency check. It returns the same 200 body on success or the standard 503 JSON error envelope on failure. No credentials, database diagnostics or object names are returned. The cancellation token also prevents a positive readiness result during drain. Upstream traffic routing must respect readiness. This endpoint does not authorize requests or gate routes by itself.

[Database::check](../../../backend/src/infrastructure/database/mod.rs) applies one deadline to acquisition and compatibility queries. The [read-only verifier](../../../backend/src/infrastructure/database/migrations.rs) compares the ordered versions, success flags and full checksums in `public._sqlx_migrations` against the embedded migration files. The [catalog query](../../../backend/src/infrastructure/database/readiness.sql) checks PostgreSQL major version 17, writable transaction defaults and the ordered column names, PostgreSQL types and nullability of all 43 tables. It also checks the current UTC weekly partition’s attachment and actual bounds. A pending detach fails the check. Keep the table definitions in this query synchronized with new migrations. The runtime role needs SELECT on migration history and schema access in addition to repository privileges. Protect the history from runtime writes.

A missing, dirty, changed or newer migration fails the exact match. Coordinate releases because older binaries may become unready when a new migration lands. Startup performs no DDL or automatic migration. Use the [migration guide](migration-guide.md) and [partition procedure](partitioning-and-retention.md) with a separate owner. The probe checks declared version compatibility and essential objects. Deployment verification still covers grants, triggers, constraints, indexes and defaults.

## Recovery, observability and shutdown

A configured pool checks connections before lending them. Subsequent probes retry naturally after an outage or migration repair. There is no cached success. A saturated pool can also time out and return 503. Distinguish that case from lost connectivity by correlating pool occupancy and server-side activity. Fix persistent credential or configuration failures at the source and restart with the corrected secret.

Each completed probe logs `ready`, `elapsed_ms`, `connections`, `idle`, `limit`, `probes` and `failed_probes` at info level. [PoolMetrics](../../../backend/src/infrastructure/database/mod.rs) tracks counts for this process. Counters reset on restart and do not replace per-query latency instrumentation. No new public metrics endpoint or external monitoring dependency is installed.

SIGINT or SIGTERM cancels the shared token. Axum stops accepting work and drains in-flight requests while the worker observes cancellation. After both finish, `AppState::close` awaits `PgPool::close`, which closes idle sessions and waits for borrowed sessions to return. The existing 30-second budget covers drain and pool closure. Exceeding it aborts remaining tasks and returns a failed process exit. See [SQLx pool shutdown](https://docs.rs/sqlx/0.8.6/sqlx/struct.Pool.html#method.close).
