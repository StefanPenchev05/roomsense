# System architecture

## Scope and status
RoomSense implements the course's room selection decision support system with Arduino sensor nodes, a Raspberry Pi 4 central server and a desktop application. Infrastructure is reported operational; all application components below are planned.

```mermaid
flowchart TD
 S[Sensors] -->|A: I2C / GPIO / analog| F[Arduino firmware]
 F -->|B: MQTT or USB serial| I[Rust ingestion]
 C[Room facilities] -->|C: HTTP JSON| I
 D[Calendar provider] -->|D: HTTPS API| I
 I --> P[(PostgreSQL)]
 P --> E[Rust decision engine]
 P --> A[Axum REST API]
 E --> A
 A <-->|E: REST JSON| U[Desktop user UI]
 A <-->|E: REST JSON| M[Desktop admin UI]
```

## Boundaries
Firmware owns acquisition, calibration, device identity and retry/buffering where hardware allows. The server owns validation, persistence, room metadata, calendar synchronization, ranking and API authorization. Desktop owns presentation and preferences, never direct database access.

Start with a modular Rust monolith and independent async ingestion tasks; no microservices required. Keep PostgreSQL and MQTT broker separate processes. For serial-only boards use a server-side serial adapter; MQTT is preferred for network-capable boards. Actual sensor buses, board, connectivity, facilities and calendar providers require confirmation.

## Decision support
Use hard constraints (availability, minimum seats, required facilities) before scoring. Map environmental measurements to [0,1] compliance using configurable, versioned profiles. Derive normalized weights from reciprocal Saaty pairwise comparisons using AHP; report consistency ratio and ask users to revise inconsistent judgments. Rank eligible rooms by weighted sum, return per-criterion contributions and deterministic tie-break. Never silently replace missing/stale readings with zero or claim a room is healthy solely from its score. Mark incomplete rooms and exclude them by default. Thresholds must be researched against applicable European/national sources, with citations, units, measurement periods and applicability; user comfort preferences do not override safety constraints.

## Interfaces
UI1: ranking, preferences, adjustable profiles, Swagger tab. UI2: historical charts, offline periods, facilities, calendar events, service status. Separate views within one desktop application subject to course acceptance. Public API access in the original brief means accessible to intended consumers; initial tailnet-only access is a deployment choice requiring instructor confirmation if internet-public access is required. JWT is optional in brief but admin authorization is required before exposing admin mutations.

## Acceptance
End-to-end demonstration: sensor -> validated reading -> database -> historical API -> ranking -> desktop. Test disconnect/reconnect, duplicates, malformed payloads, stale data and unavailable rooms. Track course report, responsibilities, milestones and actual vs planned Gantt chart.
