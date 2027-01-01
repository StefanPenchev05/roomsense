# RoomSense device authentication contract v1

[Identity index](README.md) · [Telemetry envelope](../../contracts.md) · [Device service](../../../backend/src/domains/devices/application.rs)

**Implemented** — provisioning, digest lookup, rotation, revocation, deactivation, typed extraction and serial matching. [Axum integration tests](../../../backend/tests/database/identity_http.rs) mount an isolated probe.

**Planned** — a public or private device hostname, Cloudflare route, `POST /api/v1/telemetry`, broker publication, ingestion worker and hardware verification. The production router exposes no telemetry or probe route. No firmware changes are included. Do not send live sensor data yet.

## Commission one board

1. An authorized inventory operator records a unique stable external identifier in `devices.devices.serial_number` and associates it with the physical board. Use the same case-sensitive string for `device_id` in telemetry. For compatibility with the proposed v1 profile use 1–64 ASCII letters, digits, dot, underscore or hyphen. The registry UUID is internal. Inventory creation is separate from this API.
2. An administrator with a human session sends `POST /api/v1/devices/{device_id}/credentials` using the registry **UUID** in the path. Supply `{"ttl_seconds":2592000}` for an example 30-day lifetime or `{}` for no automatic expiry. The proposed supported range is 60 to 31,536,000 seconds. Use a finite lifetime where maintenance allows.
3. The 201 response contains `credential` metadata and `token` once. Securely load only this board's serial and token through a controlled commissioning station. Never provision the administrator session, a fleet-wide key, database credentials or broker credentials. Verify the physical label, inventory row and destination before writing.
4. Prefer a secure element or protected storage where available. Otherwise restrict physical access and debug or flash readout. Keep credentials outside source, build flags, serial output, screenshots, boards shared between teams and telemetry buffers. Erase temporary provisioning data. The backend stores only a 32-byte digest. A lost token requires rotation.

## HTTPS request

Use the approved deployment hostname when assigned. Synchronize a reliable clock for certificate checks, validate the chain to a provisioned trust anchor and verify the hostname. Plan CA updates before expiry. Fail closed on verification errors, including on a development board. Never forward the bearer across redirects. A development server can use an isolated TLS proxy and a development CA trusted by the board. Keep the unencrypted Axum hop private to the proxy.

```http
POST /api/v1/telemetry HTTP/1.1
Host: <approved-device-api-host>
Authorization: Bearer <individual-device-token>
Content-Type: application/json
Content-Length: <UTF-8-body-byte-count>

{"schema_version":1,"device_id":"node-01","message_id":"boot42-100","temperature_c":21.4}
```

The token is exactly 47 ASCII characters, starting `rsd_` followed by 43 unpadded base64url characters. Provision a 48-byte buffer if storing as a C string. Treat it as opaque. Send exactly one Authorization header, one space between scheme and token, no quotes. Stream or bound the JSON separately. Never put secrets in the payload, URL or internal MQTT message. The board does no password hashing, token signing or JWT parsing.

```mermaid
sequenceDiagram
    participant B as Arduino
    participant G as Future HTTPS gateway
    participant A as AuthenticatedDevice
    participant P as PostgreSQL
    participant M as Internal Mosquitto
    B->>G: Verified TLS, bearer and JSON
    G->>A: Extract device credential
    A->>P: Digest and active device lookup
    P-->>A: Registry UUID, serial and validity
    A-->>G: DevicePrincipal or 401
    G->>G: Require exact serial match
    alt Authorized payload
        G-->>M: Planned publish under trusted identity, QoS 1
    else Mismatch
        G-->>B: 403, do not publish
    end
```

The gateway must check [DevicePrincipal::allows_telemetry](../../../backend/src/domains/devices/domain.rs) against the payload serial before using `DevicePrincipal::id` for downstream work. The server owns room assignment. A valid credential does not prove a measurement is truthful. IDs in JSON cannot override the registry. Arduino never connects to Mosquitto or PostgreSQL. MQTT QoS 1 allows redelivery. A future gateway acknowledgement and a broker PUBACK have different meanings from a database commit.

## Rotation and failure handling

```mermaid
stateDiagram-v2
    [*] --> Issued: active device
    Issued --> Expired: optional deadline
    Issued --> Revoked: explicit revocation
    Issued --> Revoked: replacement committed
    Issued --> Revoked: device deactivation
    Revoked --> [*]
    Expired --> [*]
```

A repeated issuance locks the device and revokes all predecessors in the same commit. There is **no overlap**. Schedule a short offline maintenance window. Pause sending, issue once, transfer the new token and resume. If the response is lost, issue another token. The metadata list cannot recover it. Revoke a suspected compromise immediately. Deactivation revokes all credentials and blocks issuance. A future reactivation requires new provisioning.

| HTTP result | Firmware behavior for the planned gateway |
|---|---|
| 401 | Missing, malformed, expired or revoked credential, or inactive device. Stop automatic authentication attempts. Check provisioning through the operator. |
| 403 | Wrong device identity or forbidden operation. Stop and reconcile serial and inventory. |
| 400, 413, 422 | Correct the rejected envelope before sending again. |
| 404, 405 | Verify gateway availability, path and version. These are expected if calling the future route today. |
| 429 | Respect Retry-After. The current service uses 60 seconds. Back off with jitter. |
| 503, timeout or transport failure | Retry within a capped exponential delay and bounded local queue. Retain the same message ID and body across retries. Stop on certificate failure. |

Log only a short local error category, retry count, and nonsecret message reference if needed. The final acceptance status, retention budget and route access policy must be agreed with gateway and firmware owners before rollout.
