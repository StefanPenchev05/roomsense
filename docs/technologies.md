# Technology decisions

| Layer | Selection | Rationale / tradeoff |
|---|---|---|
| Firmware | Arduino C++ | Hardware ecosystem; bounded memory and explicit error handling |
| Server | Rust, Cargo | Memory safety without GC, native binaries, explicit errors; higher learning and compile-time cost |
| HTTP | Axum, Tokio, tower-http | Async HTTP, middleware and shared state; avoid blocking runtime threads |
| Data | PostgreSQL, SQLx | Relational room metadata and time-range queries, transactions, migrations; separate service overhead |
| Serialization | Serde, serde_json | Typed JSON with validation at boundaries |
| Messaging | Mosquitto, rumqttc | Lightweight pub/sub, QoS 1; duplicates require idempotency |
| Serial alternative | tokio-serial | USB-connected boards without network support |
| External integrations | reqwest with rustls | HTTPS calendar/facilities clients with timeouts and retry |
| Ranking | Native Rust | Deterministic pure functions and unit tests; no Python runtime dependency |
| API docs | utoipa, utoipa-swagger-ui | OpenAPI generated from Rust routes/models |
| Observability | tracing, tracing-subscriber | Structured logs; avoid sensitive data |
| Desktop | Electron, React, TypeScript, Vite | Familiar web UI tooling, cross-platform; larger desktop memory footprint, no Node backend on Pi |
| Runtime | Docker Engine, Compose | Reproducible service definitions; verify ARM support |
| Delivery | GitHub Actions, GHCR, systemd timer | Hosted CI builds ARM images; Pi pulls approved releases outbound |
| Networking | Tailscale | Private team access without router changes |

Rust is chosen for safety, concurrency and resource control, not because all Node.js servers are inherently unreliable. Benchmark actual workload before claiming performance gains. Pin Rust toolchain, commit Cargo.lock and desktop lockfile, use supported versions and verify ARM64 base images. If Pi OS is 32-bit, use a matching supported target or migrate to 64-bit after backup.

## Protocol rationale
A: I2C for compatible digital sensors, analog/GPIO/SPI according to datasheet. B: MQTT over authenticated network with QoS 1, stable device identity, backoff; USB serial newline-delimited JSON alternative. C/D: HTTPS REST JSON or provider-supported API, cache with timestamps and explicit errors. E: versioned HTTP REST JSON, OpenAPI; TLS when crossing untrusted networks. Tailscale encrypts tailnet traffic but does not replace application authorization.
