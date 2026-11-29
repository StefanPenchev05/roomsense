# Repository structure

Monorepo, proposed target (not existing files):

```text
roomsense/
├── firmware/
│   ├── platformio.ini
│   ├── src/main.cpp
│   ├── lib/sensors/
│   ├── lib/communication/
│   └── test/
├── server/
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
│   ├── package.json
│   ├── electron/
│   │   ├── main.ts
│   │   └── preload.ts
│   ├── src/
│   │   ├── components/
│   │   ├── user/
│   │   ├── admin/
│   │   ├── services/
│   │   └── types/
│   └── tests/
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

API handlers translate HTTP to service calls; services orchestrate domain, repository and integration interfaces. Decision engine is pure math and must not depend on Axum or SQLx. Repositories implement persistence. main.rs wires config, database, tasks and router; lib.rs exposes testable modules. Start with one Cargo package, split workspace crates only when needed. Shared contracts are language-neutral JSON schemas/OpenAPI, not shared executable code. Generate client types from OpenAPI when stable.

Firmware and desktop build independently; desktop Electron renderer should use context isolation, sandboxing and minimal preload IPC, no Node integration. Shared schema changes require compatibility review. Never commit secrets, local databases, target/, node_modules/, build output or device credentials. Keep production state outside the checkout.
