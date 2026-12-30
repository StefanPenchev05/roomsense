# File architecture | Monorepo and module boundaries

> Repository layout specification · v1

The monorepo groups three independently built applications around language-neutral contracts and a common deployment configuration.

```mermaid
flowchart TD
    ROOT["roomsense/"] --> F["firmware/ · C++"]
    ROOT --> S["backend/ · Rust"]
    ROOT --> D["desktop/ · Dart and Flutter"]
    ROOT --> C["shared/ · JSON Schema / OpenAPI"]
    ROOT --> I["infrastructure/ · Compose / systemd"]
    ROOT --> G[".github/workflows/ · CI/CD"]
    ROOT --> DOC["docs/ · Engineering reference"]
    F -.-> C
    S -.-> C
    D -.-> C
    G --> I
```

## Repository tree

```text
roomsense/
├── firmware/
│   ├── platformio.ini
│   ├── src/main.cpp
│   ├── lib/sensors/
│   ├── lib/communication/
│   └── test/
├── backend/
│   ├── Cargo.toml
│   ├── Cargo.lock
│   ├── rust-toolchain.toml
│   ├── Dockerfile
│   ├── migrations/
│   ├── src/
│   │   ├── main.rs
│   │   ├── lib.rs
│   │   ├── config.rs
│   │   ├── error.rs
│   │   ├── api/
│   │   │   ├── mod.rs
│   │   │   ├── rooms.rs
│   │   │   ├── readings.rs
│   │   │   ├── ranking.rs
│   │   │   └── health.rs
│   │   ├── domain/
│   │   ├── ingestion/
│   │   ├── repository/
│   │   ├── services/
│   │   ├── decision_engine/
│   │   │   ├── mod.rs
│   │   │   ├── compliance.rs
│   │   │   ├── ahp.rs
│   │   │   └── ranking.rs
│   │   ├── integrations/
│   │   └── monitoring/
│   └── tests/
├── desktop/
│   ├── pubspec.yaml
│   ├── pubspec.lock
│   ├── assets/
│   ├── branding/
│   ├── lib/
│   │   ├── main.dart
│   │   ├── app/
│   │   │   ├── roomsense_app.dart
│   │   │   ├── theme.dart
│   │   │   └── navigation/
│   │   ├── features/
│   │   │   ├── overview/
│   │   │   │   ├── domain/
│   │   │   │   ├── application/
│   │   │   │   ├── infrastructure/
│   │   │   │   └── presentation/
│   │   │   ├── monitoring/
│   │   │   │   ├── application/
│   │   │   │   └── presentation/
│   │   │   ├── telemetry/
│   │   │   │   ├── domain/
│   │   │   │   ├── infrastructure/
│   │   │   │   └── presentation/
│   │   │   ├── analytics/
│   │   │   │   ├── domain/
│   │   │   │   ├── application/
│   │   │   │   ├── infrastructure/
│   │   │   │   └── presentation/
│   │   │   ├── rooms/
│   │   │   │   ├── domain/
│   │   │   │   ├── application/
│   │   │   │   ├── infrastructure/
│   │   │   │   └── presentation/
│   │   │   ├── devices/
│   │   │   ├── alerts/
│   │   │   ├── system_health/
│   │   │   ├── users/
│   │   │   │   ├── domain/
│   │   │   │   ├── application/
│   │   │   │   ├── infrastructure/
│   │   │   │   └── presentation/
│   │   │   └── settings/
│   │   │       ├── domain/
│   │   │       ├── application/
│   │   │       ├── infrastructure/
│   │   │       └── presentation/
│   │   └── shared/presentation/
│   ├── linux/
│   ├── macos/
│   ├── windows/
│   └── test/
├── shared/
│   ├── schemas/
│   ├── contracts/
│   └── fixtures/
├── infrastructure/
│   ├── docker/compose.yaml
│   ├── config/mosquitto/
│   ├── scripts/
│   └── systemd/
├── .github/workflows/
│   ├── server-ci.yml
│   └── server-release.yml
├── docs/
├── .gitignore
├── .env.example
└── README.md
```

## Rust module boundaries

| Path | Responsibility |
|---|---|
| `src/main.rs` | Application entry point, configuration, dependency wiring and async task lifecycle |
| `src/lib.rs` | Testable module exports |
| `src/config.rs` | Typed environment configuration |
| `src/error.rs` | Domain and transport error mapping |
| `src/api/` | Axum routes, HTTP DTOs and response serialization |
| `src/domain/` | Room, device, reading and preference types |
| `src/ingestion/` | MQTT / serial decoding and validation |
| `src/repository/` | SQLx queries and transactions |
| `src/services/` | Application orchestration |
| `src/decision_engine/` | Compliance functions, AHP weights and ranking; independent of HTTP and SQL |
| `src/integrations/` | Facilities and calendar adapters |
| `src/monitoring/` | Device status, health and diagnostics |
| [`migrations/`](../backend/migrations) | [Versioned PostgreSQL schema and SQLx procedures](backend/database/README.md) |
| `tests/` | Integration and contract tests |

```mermaid
flowchart LR
    API["api/"] --> S["services/"]
    I["ingestion/"] --> S
    S --> D["domain/"]
    S --> E["decision_engine/"]
    S --> R["repository/"]
    R --> P[("PostgreSQL")]
```

## Other application boundaries

| Directory | Ownership |
|---|---|
| firmware/src and lib | Acquisition loop, sensor drivers and communication adapters |
| desktop/lib/app | Flutter application, dependency wiring, theme and navigation shell |
| desktop/lib/features | [Feature modules](../desktop/README.md#feature-first-architecture) with internal layers as needed |
| desktop/lib/shared/presentation | Reusable filters, loading states, translations and illustrations |
| desktop/linux, macos and windows | Native desktop runners |
| shared/schemas | Telemetry JSON schemas |
| shared/contracts | Versioned API contracts |
| shared/fixtures | Cross-component test examples |
| infrastructure | Production topology and release scripts |

The source tree excludes secrets, build output, local databases and device credentials. Cargo.lock and desktop dependency lockfiles capture dependency resolution. One Cargo package defines the initial Rust service boundary; firmware and desktop have independent build systems.

## Production filesystem

```text
/opt/roomsense/
├── config/
├── scripts/
└── compose.yaml
/etc/roomsense/
└── server.env
/var/lib/roomsense/
├── backups/
├── deployment-state/
└── releases/
```

| Location | Ownership and function |
|---|---|
| /opt/roomsense | Root-controlled deployment configuration |
| /etc/roomsense | Restricted credentials and environment, outside Git |
| /var/lib/roomsense | Restricted release metadata, backups and state |
| Docker named volumes | PostgreSQL and MQTT persistent storage |

The production filesystem is distinct from developers' Git checkouts. The directories and protected environment file are verified on the Pi; Compose and application files are part of the target layout.

[System architecture](architecture.md) · [Production topology](deployment.md)
