# Connection pooling · Lesson 20

[DatabaseConfig](../../../backend/src/config/database.rs) reads the environment through [AppConfig::load](../../../backend/src/config/app_config.rs). [AppState::new](../../../backend/src/state.rs) constructs a single [Database](../../../backend/src/infrastructure/database/mod.rs) and wires [Services](../../../backend/src/services.rs) with clones of its `PgPool`. Router state uses shared ownership. Each clone refers to the same pool, idle connections and limit.

| Environment variable | Default | Rationale |
|---|---|---|
| `ROOMSENSE_DATABASE_URL` | Required in production | Explicit PostgreSQL host and database name. Supply credentials through private runtime configuration. |
| `ROOMSENSE_DATABASE_MIN_CONNECTIONS` | 1 | Keep a warm session for short requests. Zero allows a fully idle pool. |
| `ROOMSENSE_DATABASE_MAX_CONNECTIONS` | 5 | Limit backend processes, buffers and concurrent work on the four-core Pi. |
| `ROOMSENSE_DATABASE_ACQUIRE_TIMEOUT_MS` | 2000 | Limit waiting for a connection and cap the entire readiness probe. |
| `ROOMSENSE_DATABASE_IDLE_TIMEOUT_SECS` | 300 | Release spare idle sessions after bursts. |
| `ROOMSENSE_DATABASE_MAX_LIFETIME_SECS` | 1800 | Gradually replace aging connections. |

The [example configuration](../../../backend/.env.example) contains no password. `postgres://` and `postgresql://` are accepted. Use a protected secret source, URL-encode credentials, and use `sslmode=verify-full` with an appropriate trusted CA for a TLS-enabled deployment. SQLx supports rustls with native roots. The pool does not force TLS on an isolated local container. Keep `DATABASE_URL` for the migration CLI separate from the application URL and role. Use the same database with distinct privileges.

A malformed URL, nonnumeric or zero timeout, zero maximum, or a minimum above the maximum fails startup. When the URL is omitted in development or tests there is no pool. In that case the server can answer liveness but cannot report readiness.

## What happens on a request

```mermaid
sequenceDiagram
    participant Service as Domain operation
    participant Pool as Shared PgPool
    participant PG as PostgreSQL
    Service->>Pool: Acquire or begin transaction
    alt Idle connection
        Pool->>PG: Check connection
    else Below limit
        Pool->>PG: Establish session
    else All sessions busy
        Pool->>Pool: Wait in fair queue until deadline
    end
    alt Connection acquired
        Service->>PG: Execute bound queries on leased session
        PG-->>Service: Typed rows or failure
        Service->>Pool: Release when work ends
    else Deadline exceeded
        Pool-->>Service: Unavailable
    end
```

PostgreSQL uses a backend process per client connection. SQLx multiplexes independent operations by leasing those connections. A transaction occupies one session throughout its lifetime. Avoid network calls, hashing or scoring while holding it. Enabling `test_before_acquire` costs a liveness round trip but helps retire broken connections. SQLx replenishes the minimum on a best-effort basis. A lazy pool lets the startup probe bound the initial wait and permits later reconnection. See [SQLx Pool](https://docs.rs/sqlx/0.8.6/sqlx/struct.Pool.html) and [PoolOptions](https://docs.rs/sqlx/0.8.6/sqlx/pool/struct.PoolOptions.html).

Each new session sets UTC, a 15-second statement timeout and a five-second lock timeout. These are separate from acquisition and from the 30-second shutdown budget. Long rollups and exports need bounded batches or a separately reviewed execution budget. Idle and lifetime settings recycle connections without interrupting an active transaction.

Five sessions are a starting point for the reference 20 users. Raising the cap may reduce queue time but adds per-session memory, per-sort and hash memory, lock contention and storage pressure alongside Mosquitto and the application. Reserve PostgreSQL slots for administration and migrations. Compare probe durations, active work, idle count, CPU, WAL and storage latency on the Pi. The two-second deadline bounds failure handling. The normal p95 response target of 500 ms still requires workload testing.
