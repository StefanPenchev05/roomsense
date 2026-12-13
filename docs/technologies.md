# Technology stack | Engineering rationale

> Selected stack · v1 design

RoomSense separates embedded acquisition, native server processing and desktop presentation. Each runtime is selected for its workload rather than imposing one language on the entire system.

```mermaid
flowchart LR
    A["Arduino C++"] -->|"MQTT / serial"| B["Mosquitto / rumqttc"]
    B --> R["Rust / Tokio"]
    R <-->|SQLx| P[("PostgreSQL")]
    R --> X["Axum / Serde / Utoipa"]
    X <-->|REST JSON| D["Electron / React / TypeScript"]
```

## Embedded layer

| Technology | Function | Rationale |
|---|---|---|
| Arduino C++ | Sensor drivers, acquisition loop, payload encoding | Mature hardware ecosystem and explicit resource control on microcontrollers |
| PlatformIO | Firmware build and library management | Reproducible board-specific configurations and independent firmware tests |
| I²C / SPI / GPIO / analog | Electrical sensor interfaces | Protocol selected according to each sensor datasheet |
| MQTT QoS 1 | Network telemetry | Lightweight publish/subscribe with acknowledged delivery; duplicate messages handled by ingestion |
| USB serial | Wired telemetry alternative | Works without network-capable Arduino hardware |

## Server layer

| Technology | Function | Rationale |
|---|---|---|
| Rust / Cargo | Native application and dependency management | Memory safety without garbage collection, explicit error handling, predictable resource control |
| Tokio | Async runtime | Concurrent HTTP requests, MQTT ingestion and external synchronization without a thread per connection |
| Axum / tower-http | HTTP routing and middleware | Typed extractors, composable middleware and Tokio integration |
| Serde / serde_json | Serialization | Typed JSON boundaries shared with firmware and desktop contracts |
| SQLx | Database driver and migrations | Async PostgreSQL access and explicit SQL; compile-time checking available for supported query macros |
| PostgreSQL | Relational and historical data | Foreign keys, transactions, indexed time ranges and room/facility relationships |
| Eclipse Mosquitto | MQTT broker | Decouples device publishers from backend consumers |
| rumqttc | Rust MQTT client | Asynchronous broker connection and subscription |
| tokio-serial | Serial adapter | Async acquisition from USB-connected boards |
| reqwest / rustls | External HTTPS clients | Calendar and facilities integration |
| Native Rust | Decision engine | Pure mathematical functions, deterministic tests and no separate Python runtime |
| utoipa / Swagger UI | OpenAPI contract and interactive API reference | API documentation tied to typed Rust models and endpoints |
| tracing / tracing-subscriber | Structured logging | Correlation of ingestion, HTTP requests and deployment diagnostics |

Rust's benefits are memory safety and runtime control; the tradeoffs are compile time and a steeper learning curve. Performance and reliability are measured properties of the implementation, not guarantees of language choice.

## Desktop layer

| Technology | Function | Rationale |
|---|---|---|
| Electron | Cross-platform desktop shell | Native window lifecycle and packaging around web UI |
| React | Component-based UI | Reusable room cards, preferences, rankings and monitoring views |
| TypeScript | Typed client contracts | Explicit request/response models and compile-time checks |
| Vite | Frontend build tooling | Independent desktop development and bundling |

Electron includes a Node.js runtime on the desktop only. The Raspberry Pi backend remains native Rust. Electron trades higher client memory usage for cross-platform UI development.

## Runtime and delivery

| Technology | Function | Rationale |
|---|---|---|
| Ubuntu ARM64 / Raspberry Pi 4 | Production host | Existing always-on infrastructure |
| Docker Engine / Compose | Container execution and service topology | Reproducible environments, isolated dependencies, persistent named volumes |
| GitHub Actions | Hosted CI and ARM64 builds | Testing and compilation outside the resource-limited production host |
| GHCR | Container image registry | Commit-tagged releases and immutable digest identities |
| systemd | Deployment timer and service | OS-managed periodic release checks and restart lifecycle |
| Cloudflare Tunnel / cloudflared | Outbound private network connector | Remote access without router administration or inbound port forwarding |
| Cloudflare Zero Trust / Cloudflare One Client (WARP) | Developer identity, routing and access policy | Email-based enrollment, narrowly scoped private routing and SSH access control |
| Git / GitHub | Source control and review | Independent branches, pull requests and protected production history |

[Production topology →](deployment.md) · [System architecture →](architecture.md)
