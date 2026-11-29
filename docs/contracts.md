# Data and API contracts | RoomSense v1

> Interface specification

## Telemetry envelope

MQTT topic: `roomsense/v1/devices/{device_id}/telemetry`

```json
{"schema_version":1,"device_id":"node-01","message_id":"boot42-100","observed_at":"2026-01-01T10:00:00Z","temperature_c":21.4,"co2_ppm":650,"humidity_pct":45.2,"sound_dba":35.0}
```

| Field | Meaning |
|---|---|
| schema_version | Payload compatibility version |
| device_id | Registered device identity, matched to authenticated topic |
| message_id | Device-scoped deduplication key |
| observed_at | UTC measurement timestamp; optional when device clock is unavailable |
| temperature_c | Degrees Celsius |
| co2_ppm | Carbon dioxide concentration in parts per million |
| humidity_pct | Relative humidity percentage |
| sound_dba | Calibrated A-weighted sound level |

The server records reception time separately, resolves room assignment and attaches quality flags. Missing device timestamps carry a server-time source marker. Missing individual sensor measurements remain explicitly missing. Invalid values, unknown devices and unsupported schemas are rejected. Raw microphone ADC values are not dBA. QoS 1 duplicates are absorbed by the unique device/message key. Telemetry is non-retained; heartbeat, last-seen and optional last-will messages describe connectivity.

## Relational data model

```mermaid
erDiagram
    ROOMS ||--o{ DEVICES : contains
    ROOMS ||--o{ READINGS : records
    DEVICES ||--o{ READINGS : produces
    ROOMS ||--o{ ROOM_FACILITIES : has
    FACILITIES ||--o{ ROOM_FACILITIES : describes
    ROOMS ||--o{ CALENDAR_EVENTS : reserves
    DEVICES ||--o{ DEVICE_STATUS_EVENTS : reports
```

| Entity | Key fields |
|---|---|
| rooms | id, name, capacity |
| facilities | id, name |
| room_facilities | room_id, facility_id, quantity |
| devices | id, room_id, last_seen_at |
| readings | id, device_id, room_id, message_id, observed_at, received_at, quality, temperature_c, co2_ppm, humidity_pct, sound_dba |
| calendar_events | id, room_id, provider_id, start_at, end_at, synced_at |
| comfort_profiles | id, version, criteria |
| device_status_events | id, device_id, status, occurred_at |

PostgreSQL uses UTC timestamptz, foreign keys, a unique (device_id, message_id) constraint and a (room_id, observed_at) index. Readings preserve historical room assignment. SQLx migrations version the schema independently of application releases.

## REST interfaces

| Method | Path | Purpose |
|---|---|---|
| GET | /api/v1/rooms | Room catalog |
| GET | /api/v1/rooms/{id}/facilities | Facilities |
| GET | /api/v1/rooms/{id}/readings?from=&to=&limit=&cursor= | Historical telemetry |
| GET | /api/v1/rooms/{id}/calendar?from=&to= | Events |
| GET | /api/v1/devices/{id}/status | Connectivity history |
| POST | /api/v1/rankings | Preferences, constraints and ranking |
| GET | /health/live | Process liveness |
| GET | /health/ready | Dependency readiness |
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
