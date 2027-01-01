# Data and API contracts | RoomSense v1

> Interface specification

## Telemetry envelope

The [device authentication contract](backend/identity/firmware-authentication-contract.md) specifies HTTPS from Arduino to a future Axum gateway. Only authenticated backend components will use the internal MQTT topic `roomsense/v1/devices/{device_id}/telemetry`

```json
{"schema_version":1,"device_id":"node-01","message_id":"boot42-100","observed_at":"2026-01-01T10:00:00Z","temperature_c":21.4,"co2_ppm":650,"humidity_pct":45.2,"sound_dba":35.0}
```

| Field | Meaning |
|---|---|
| schema_version | Payload compatibility version |
| device_id | Registered device identity, matched to authenticated registry serial before internal publication |
| message_id | Device-scoped deduplication key |
| observed_at | UTC measurement timestamp; optional when device clock is unavailable |
| temperature_c | Degrees Celsius |
| co2_ppm | Carbon dioxide concentration in parts per million |
| humidity_pct | Relative humidity percentage |
| sound_dba | Calibrated A-weighted sound level |

The server records reception time separately, resolves room assignment and attaches quality flags. Missing device timestamps carry a server-time source marker. Missing individual sensor measurements remain explicitly missing. Invalid values, unknown devices and unsupported schemas are rejected. Raw microphone ADC values are not dBA. QoS 1 duplicates are absorbed by the unique device/message key. Telemetry is non-retained; heartbeat, last-seen and optional last-will messages describe connectivity.

## Relational data model

The [PostgreSQL foundation](backend/database/README.md) stores each accepted envelope in `telemetry.ingested_messages` under the device and message key. The server maps `observed_at` to `measured_at` or records a server-time fallback. Each channel has an individual row in weekly `telemetry.measurements` partitions. `telemetry.latest_measurements` supplies the current projection.

[Device assignments](backend/database/entity-relationship-diagram.md#devices-and-deployments) preserve room history. Calendar mappings connect rooms to provider events. The [data dictionary](backend/database/data-dictionary.md) describes the actual SQLx schema. The [health routes](backend/database/database-lifecycle.md), [identity and credential operations](backend/identity/api-contracts.md) and `GET /openapi.json` are implemented. Other operations below remain interface plans, including Swagger UI and connectivity history.

## REST interfaces

| Method | Path | Purpose |
|---|---|---|
| GET | /api/v1/rooms | Room catalog |
| GET | /api/v1/rooms/{id}/facilities | Facilities |
| GET | /api/v1/rooms/{id}/readings?from=&to=&limit=&cursor= | Historical telemetry |
| GET | /api/v1/rooms/{id}/calendar?from=&to= | Events |
| GET | /api/v1/devices/{id}/status | Connectivity history |
| POST | /api/v1/rankings | Preferences, constraints and ranking |
| GET | /api/v1/health/live | Process liveness |
| GET | /api/v1/health/ready | PostgreSQL and schema readiness, 503 when unavailable |
| GET | /openapi.json | Machine-readable contract |
| GET | /swagger-ui/ | Interactive documentation |

API1 exposes input data; API2 exposes decision results. The ranking request uses structured JSON for time interval, capacity, facilities, pairwise comparisons and desired profiles. Its response includes sorted room IDs, scores, weights, consistency ratio, criterion breakdown, measurement freshness, exclusions and profile version.

```mermaid
sequenceDiagram
    participant UI as Desktop
    participant API as Axum
    participant DB as PostgreSQL
    participant DSS as Decision engine
    UI->>API: POST /api/v1/rankings
    API->>DB: Read room state and measurements
    DB-->>API: Room data
    API->>DSS: Constraints, profiles, comparisons, data
    DSS-->>API: Ranked rooms and explanations
    API-->>UI: JSON response
```

Time ranges and pagination are bounded. Calendar overlap is defined by start < requested_end AND end > requested_start. Future availability and estimated environmental conditions are separate concepts. Input validation, consistent error envelopes and authorization define the transport boundary.

The JSON-body ranking interface is a design choice; the original course brief's interpretation of REST parameters remains an acceptance question.
