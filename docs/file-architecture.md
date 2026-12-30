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
│   ├── build.rs
│   ├── migrations/
│   ├── src/
│   │   ├── main.rs
│   │   ├── lib.rs
│   │   ├── app.rs
│   │   ├── application.rs
│   │   ├── services.rs
│   │   ├── state.rs
│   │   ├── config/
│   │   ├── api/
│   │   ├── domains/
│   │   ├── infrastructure/database/
│   │   ├── lifecycle/
│   │   ├── middleware/
│   │   └── observability/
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
│   ├── backend.yml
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
| `src/config/` | Typed environment and connection settings |
| `src/api/` | Axum handlers and public error mappings |
| `src/application.rs` | Shared application failure categories |
| `src/domains/` | Context-owned entities, application ports, services and PostgreSQL adapters |
| `src/infrastructure/database/` | Shared pool, compatibility and driver error translation |
| `src/services.rs`, `src/state.rs` | [Repository composition](backend/database/repository-architecture.md) and shared application state |
| `src/lifecycle/`, `src/observability/` | Cancellation, signals and operational logs |
| [`migrations/`](../backend/migrations) | [Versioned PostgreSQL schema and SQLx procedures](backend/database/README.md) |
| `tests/` | Integration and contract tests |

```mermaid
flowchart LR
    API["api/"] --> S["state.rs"]
    S --> C["services.rs"]
    C --> A["Domain operations"]
    C --> R["PostgreSQL adapters"]
    A --> P["Inner repository contracts"]
    R --> P
    R --> DB[("Shared PgPool")]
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
