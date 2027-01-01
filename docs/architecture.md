# RoomSense | From sensor readings to room recommendations

> Architecture reference · v1 design

RoomSense answers a practical question: **which available room best matches the needs of a student or teacher?** It combines physical measurements, room facilities, calendar availability and individual comfort preferences into an explainable ranking.

## 01 · The three layers

```mermaid
flowchart TB
    subgraph EDGE["01 — Sensing layer · Arduino / C++"]
        direction LR
        S["Temperature · CO₂<br/>Humidity · Sound"] -->|"I²C / SPI / GPIO / analog"| MCU["Arduino<br/>Sampling and encoding"]
    end
    subgraph CORE["02 — Processing layer · Raspberry Pi 4 / ARM64"]
        direction TB
        MQ["Mosquitto<br/>MQTT broker"] --> ING["Rust ingestion<br/>Validation and deduplication"]
        ING --> DB[("PostgreSQL<br/>Measurements and room state")]
        FAC["Facilities / calendar adapters"] --> DB
        DB --> DSS["Rust decision engine<br/>Compliance · AHP · ranking"]
        DB --> HTTP["Axum REST API"]
        DSS --> HTTP
    end
    subgraph CLIENT["03 — Presentation layer · Flutter / Dart"]
        direction LR
        UI["Student / teacher<br/>Preferences and ranking"]
        ADMIN["Administrator<br/>History and device status"]
        SW["Swagger UI<br/>API reference"]
    end
    MCU -.->|"HTTPS · JSON via planned tunnel"| HTTP
    HTTP -.->|"Internal MQTT QoS 1"| MQ
    HTTP <-->|"REST / JSON"| UI
    HTTP <-->|"REST / JSON"| ADMIN
    HTTP --> SW
    classDef edge fill:#dcfce7,stroke:#16a34a,color:#172033
    classDef core fill:#ffedd5,stroke:#c87941,color:#172033
    classDef data fill:#dbeafe,stroke:#2563eb,color:#172033
    classDef client fill:#f3e8ff,stroke:#9333ea,color:#172033
    class S,MCU edge
    class ING,DSS,HTTP,FAC core
    class DB,MQ data
    class UI,ADMIN,SW client
```

| Layer | Responsibility | Boundary |
|---|---|---|
| Arduino | Sampling, calibration, device identity, message encoding | No ranking or database access |
| Raspberry Pi | Ingestion, persistence, integrations, decision engine, HTTP API | Single source of authoritative room data |
| Desktop | Preferences, rankings, historical charts and administration | Access through REST, not PostgreSQL or MQTT |

The backend is a **modular monolith**: a single Rust application with explicit internal modules, asynchronous background tasks and independent PostgreSQL and Mosquitto processes. This avoids distributed-service overhead while preserving clear boundaries for parallel team development.

## 02 · The communication interfaces

| Interface | Endpoints | Protocol and purpose |
|---|---|---|
| A | Sensor ↔ Arduino | I²C, SPI, GPIO or analog according to sensor electrical interface |
| B | Arduino ↔ Pi | [HTTPS device authentication](backend/identity/firmware-authentication-contract.md) through a planned gateway, with MQTT QoS 1 internal to the backend |
| C | Facilities source ↔ Pi | HTTP/REST JSON adapter, with local persisted room metadata |
| D | Calendar source ↔ Pi | HTTPS provider API, cached events and synchronization timestamps |
| E | Desktop ↔ Pi | Versioned REST/JSON, OpenAPI documentation |

MQTT decouples sensor sampling from database availability and application clients. HTTP expresses request/response operations such as retrieving a room or computing a ranking. The two interfaces serve different workloads.

## 03 · Anatomy of a measurement

```mermaid
sequenceDiagram
    participant S as Sensor
    participant A as Arduino
    participant G as Future HTTPS gateway
    participant M as Mosquitto
    participant R as Rust ingestion
    participant P as PostgreSQL
    S->>A: Temperature sample
    A->>G: Device bearer and telemetry JSON via HTTPS
    G->>G: Check credential and payload identity
    G->>M: Publish internally (QoS 1)
    M-->>G: PUBACK
    M->>R: Deliver telemetry
    R->>R: Validate schema, identity, units
    R->>P: Insert with unique device/message ID
    P-->>R: Commit or duplicate
```

A reading carries a device ID, message ID, timestamp and measurements. The server resolves the registered room, records reception time and preserves measurement quality. MQTT QoS 1 permits duplicate delivery; the database uniqueness constraint makes ingestion idempotent. PUBACK confirms broker receipt, not database persistence.

[Telemetry format and database schema →](contracts.md)

## 04 · Inside the Rust backend

[Identity and Access](backend/identity/README.md), health checks and the OpenAPI JSON endpoint are implemented. The telemetry gateway and broker worker remain planned.

```mermaid
flowchart TD
    A["Axum routes / HTTP DTOs"] --> S["Application services"]
    I["Internal MQTT ingestion"] --> S
    S --> D["Domain models"]
    S --> E["Decision engine<br/>Pure mathematical functions"]
    S --> R["Repository interfaces"]
    R --> SQL["SQLx / PostgreSQL"]
    X["Calendar / facilities adapters"] --> S
    C["Configuration / tracing"] -.-> A
    C -.-> I
    C -.-> S
```

| Module | Function |
|---|---|
| API | HTTP routing, request validation, response serialization |
| Ingestion | Sensor message decoding, quality checks, deduplication |
| Services | Coordinates database queries, integrations and ranking |
| Domain | Room, device, reading and preference types |
| Repository | SQL queries, transactions and persistence |
| Decision engine | Compliance curves, AHP weights, consistency and scoring |
| Monitoring | Device last-seen timestamps, readiness and structured logs |

The decision engine has no HTTP or database dependencies. Its inputs and outputs are ordinary Rust types, allowing deterministic unit tests without a running server.

## 05 · How a room receives a score

```mermaid
flowchart LR
    R["Room records"] --> F{"Availability, seats,<br/>required facilities"}
    F -->|Ineligible| X["Excluded with reason"]
    F -->|Eligible| N["Normalize sensor<br/>measurements to 0–1"]
    P["Desired comfort profiles"] --> N
    U["Saaty pairwise preferences"] --> A["AHP weights<br/>and consistency ratio"]
    N --> W["Weighted aggregation"]
    A --> W
    W --> O["Ranked rooms<br/>Scores and explanations"]
```

AHP expresses relative importance through reciprocal pairwise comparisons. The normalized weights sum to one. Each environmental measurement maps to a compliance value between zero and one through a versioned comfort profile.

**Room score:** S = Σ(wᵢ × fᵢ(xᵢ)), where wᵢ is the AHP weight and fᵢ is the compliance function for measurement xᵢ.

Illustrative example (not a regulatory profile):

| Criterion | Weight | Room A compliance | Room B compliance |
|---|---:|---:|---:|
| Temperature | 0.30 | 0.90 | 0.70 |
| CO₂ | 0.40 | 0.70 | 0.95 |
| Sound | 0.20 | 0.80 | 0.90 |
| Humidity | 0.10 | 1.00 | 0.80 |
| **Score** | **1.00** | **0.81** | **0.85** |

Room B ranks first despite its lower temperature score. The result reflects the higher importance of CO₂. Missing or stale data is flagged rather than converted to zero; incomplete rooms are excluded by default. Safety constraints remain independent of adjustable comfort preferences. Regulatory thresholds and measurement periods are not defined by this example.

## 06 · The desktop application

```mermaid
flowchart LR
    U["User preferences"] --> R["Flutter user interface"]
    A["Admin views"] --> R
    R --> C["Typed REST client"]
    C <-->|"JSON"| API["Axum API"]
    API --> O["OpenAPI / Swagger"]
    R --> V["Rankings · charts · status"]
```

The user interface presents room scores, criterion contributions, adjustable desired profiles and pairwise Saaty preferences. The administrator interface presents historical readings, disconnected-device periods, facilities and calendar events. Swagger exposes the two API families: input data and decision results.

The [Flutter desktop application](../desktop/README.md) shares a Dart codebase across Windows, macOS and Linux. The prototype uses [feature-first modules](../desktop/README.md#feature-first-architecture). Overview presents simulated measurements, device and service connectivity, historical trends and alerts from one snapshot. Live monitoring uses the same feed to compare rooms, devices and sensors, inspect individual readings and highlight threshold crossings. Pausing the display leaves data collection running. Analytics derives historical trends, room statistics, period comparisons and CSV exports from the same seven-day series as Overview. Room Management stores local room information, dated device assignments and threshold revisions. The simulator applies these records at sample time, so moving a device or retiring a room preserves the original room IDs in Analytics and CSV exports. Settings stores local preferences independently of the server and applies them across the four data views. The other four sections have placeholder pages. The account menu opens a separate personal profile. The users module combines a simulated identity and read-only workspace permissions with locally saved profile details and activity. Profile shortcuts use the existing Settings preferences. Account security and sessions are simulated. Domain and application code run independently of Flutter. The REST client in this diagram describes future work.

## 07 · Production boundary

The Raspberry Pi hosts the Rust application, PostgreSQL and Mosquitto through Docker Compose. GitHub Actions produces ARM64 container releases; a systemd timer on the Pi initiates outbound pulls. Cloudflare Tunnel (`cloudflared`) and Cloudflare One Client (WARP) provide identity-controlled private SSH access without router port forwarding. Developers connect to the Pi's persistent virtual address `10.250.250.1` using their individual Linux accounts; see the [developer connection guide](deployment.md#developer-ssh-access).

[Production architecture and release flow →](deployment.md) · [Technology rationale →](technologies.md) · [Module and file architecture →](file-architecture.md)

## Design scope

This reference describes the selected architecture, not a claim that every service is running. Board and sensor models, facilities/calendar providers, regulatory comfort profiles, course acceptance of combined desktop views and internet-public API access remain open design parameters. Initial API access is designed to be restricted; the current Cloudflare developer route permits SSH only. Private API access requires a separate authorized policy or SSH forwarding where permitted. Public access in the original course brief is a separate acceptance question.
