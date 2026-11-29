# Data and API contracts (proposed v1)

## Telemetry
MQTT topic roomsense/v1/devices/{device_id}/telemetry. Example JSON:
```json
{"schema_version":1,"device_id":"node-01","message_id":"boot42-100","observed_at":"2026-01-01T10:00:00Z","temperature_c":21.4,"co2_ppm":650,"humidity_pct":45.2,"sound_dba":35.0}
```
Server resolves room assignment from registered device ID; authenticated device identity must match topic and payload. Record received_at separately. If device lacks reliable clock, omit observed_at and mark timestamp source server. Sound dBA requires calibrated hardware; do not label raw ADC as dBA. Reject nonfinite or invalid values, unknown devices and unsupported schemas; allow explicitly missing individual sensor fields with quality flags. Unique (device_id,message_id) for retry deduplication. No retained telemetry; use heartbeat/last-seen and optional MQTT last will for disconnect inference.

## PostgreSQL
rooms(id,name,capacity); facilities(id,name); room_facilities(room_id,facility_id,quantity); devices(id,room_id,last_seen_at); readings(id,device_id,room_id,message_id,observed_at,received_at,quality,temperature_c,co2_ppm,humidity_pct,sound_dba); calendar_events(id,room_id,provider_id,start_at,end_at,synced_at); comfort_profiles(id,version,criteria); device_status_events(id,device_id,status,occurred_at). Use UTC timestamptz, foreign keys, unique deduplication key and (room_id,observed_at) index. Preserve historical room assignment. Use SQLx migrations, backup and retention policy; do not delete data on release.

## REST
| Method | Path | Purpose |
|---|---|---|
| GET | /api/v1/rooms | Rooms |
| GET | /api/v1/rooms/{id}/facilities | Facilities |
| GET | /api/v1/rooms/{id}/readings?from=&to=&limit=&cursor= | Historical telemetry |
| GET | /api/v1/rooms/{id}/calendar?from=&to= | Events |
| GET | /api/v1/devices/{id}/status | Connectivity history |
| POST | /api/v1/rankings | Preferences, constraints and ranking |
| GET | /health/live | Process liveness |
| GET | /health/ready | Dependency readiness |
| GET | /openapi.json | Contract |
| GET | /swagger-ui/ | Documentation |

Ranking request includes time interval, capacity/facility constraints, pairwise comparisons and desired profiles. Response includes sorted room IDs, scores, weights, consistency ratio, criterion breakdown, measurement freshness, exclusions and profile version. POST uses JSON body for structured preferences; verify instructor accepts body parameters rather than query parameters. API1 covers input data; API2 covers decision output. Use bounded pagination and intervals, consistent error envelope, validation and access control. Calendar overlap is start < requested_end AND end > requested_start. Future availability does not imply future environmental conditions; label current/historical estimates as such.
