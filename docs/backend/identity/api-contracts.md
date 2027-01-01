# Axum and OpenAPI contracts

[Identity index](README.md) · [Routes](../../../backend/src/api/identity.rs) · [DTOs](../../../backend/src/api/dto.rs) · [Error envelope](../../../backend/src/api/error.rs)

`GET /openapi.json` serves OpenAPI 3.1 generated from [utoipa](https://docs.rs/utoipa/5.5.0/utoipa/) handler annotations and Rust schemas. [Shared transport rules](../../../backend/src/api/openapi.rs) add errors, challenges and the two bearer schemes. `userSession` protects human requests. `deviceCredential` is reserved for the future gateway. No device API accepts it yet. Public `GET /api/v1/health/live` and `GET /api/v1/health/ready` keep their existing behavior.

## Human HTTP surface

Paths below share `/api/v1`. Send JSON objects with `Content-Type: application/json` when input is listed. Extra JSON fields are rejected. IDs in paths and cursors are UUIDs. Timestamps are UTC RFC 3339. Authenticated calls carry one `Authorization: Bearer <session>` header. Login and device issuance are the only responses containing a raw bearer. Never resend credentials in a query or cookie.

| Method and path | Authority | Input | Success |
|---|---|---|---|
| POST `/auth/register` | Public | email, first_name, last_name, password | 201 UserView, viewer |
| POST `/auth/login` | Public | email, password | 200 token, session_id, expires_at |
| POST `/auth/logout` | Self | None | 204, repeat with revoked token gives 401 |
| POST `/auth/password/forgot` | Public | email | Empty 202 with capture enabled, otherwise 503 |
| POST `/auth/password/reset` | Reset token | token, new_password | 204, all sessions revoked |
| GET `/account/me` | Self | None | 200 UserView |
| PATCH `/account/me` | Self | first_name, last_name | 204 |
| POST `/account/password/change` | Self | current_password, new_password | 204, current session retained |
| GET `/account/sessions` | Self | None | 200 active SessionView array |
| DELETE `/account/sessions/{session_id}` | Self | None | 204, may revoke current |
| POST `/account/sessions/revoke-others` | Self | None | 204 even when none remain |
| GET `/admin/users` | Administrator | Optional `?after=<uuid>` | 200 up to 50 ascending UserViews, use last ID to continue |
| GET `/admin/users/{user_id}` | Administrator | None | 200 UserView |
| PATCH `/admin/users/{user_id}/status` | Administrator, other user | active boolean | 204 |
| PUT `/admin/users/{user_id}/roles` | Administrator, other user | role string | 204, replaces grants |
| GET `/devices/{device_id}/credentials` | Administrator | None | 200 newest 100 CredentialViews, empty if unknown |
| POST `/devices/{device_id}/credentials` | Administrator | `{}` or ttl_seconds | 201 credential and token, replaces prior secrets |
| DELETE `/devices/{device_id}/credentials/{credential_id}` | Administrator | None | 204 |
| POST `/devices/{device_id}/deactivate` | Administrator or operator | None | 204, revokes credentials |

[Password and name limits](authentication.md) apply after normalization of profile fields. `UserView` includes id, email, first_name, last_name, status and roles. `SessionView` carries id, created_at, expires_at, last_used_at and current. `CredentialView` carries id, created_at, expires_at and revoked_at. Null timestamps mean the corresponding event has not occurred or no expiration was configured. No DTO includes a verifier or digest.

## Request order

```mermaid
sequenceDiagram
    participant C as Client
    participant T as TraceLayer
    participant A as Axum
    participant I as Identity
    participant P as PostgreSQL
    C->>T: Authenticated request
    T->>A: Number and route template
    A->>A: Deadline and authentication extractor
    A->>I: Verify bearer purpose and digest
    I->>P: Session, account, grants and database time
    P-->>I: Snapshot
    I-->>A: Trusted principal or failure
    A->>A: Extract path and limited JSON if required
    A->>I: Authorized use case
    I->>P: Recheck and write for mutations
    A-->>T: DTO or error, no-store
    T-->>C: HTTP response
```

[TraceLayer](../../../backend/src/middleware/request_logging.rs) assigns a process-local request number and logs the route template, method, status and latency. It does not trust a caller-supplied request ID. [protect](../../../backend/src/api/authentication.rs) marks the header sensitive, sets a 20-second deadline and adds `Cache-Control: no-store`. Axum applies the 16 KiB extraction limit to JSON bodies. [FromRequestParts](https://docs.rs/axum/latest/axum/extract/trait.FromRequestParts.html) runs before the body extractor. Anonymous operations admit normalized keys within application services before expensive work. The device service limits the presented credential before lookup. Application permissions run independently of routing. Timeouts map to 503.

## Errors

An error looks like `{"error":{"code":"UNAUTHORIZED","message":"Authentication is required."}}`. Use the status and code. Message wording is for humans.

| Status | Code and meaning |
|---|---|
| 400 | BAD_REQUEST for malformed JSON, content type, path or query |
| 401 | UNAUTHORIZED for missing, invalid, expired or revoked proof. Includes `WWW-Authenticate: Bearer realm="RoomSense"` |
| 403 | FORBIDDEN for permission or self-administration denial |
| 404 | NOT_FOUND for inaccessible or missing resources, including foreign sessions |
| 405 | METHOD_NOT_ALLOWED for unsupported verbs |
| 409 | CONFLICT for a duplicate account |
| 413 | PAYLOAD_TOO_LARGE for oversized JSON |
| 422 | VALIDATION_FAILED for invalid fields, policy or unusable reset link |
| 429 | RATE_LIMITED with `Retry-After: 60` for a rate window or saturated hash slots |
| 500 | INTERNAL_SERVER_ERROR with no driver details |
| 503 | SERVICE_UNAVAILABLE for dependency, delivery configuration, timeout or retryable database failure |

Use TLS and bearer header transport as in [RFC 6750](https://datatracker.ietf.org/doc/html/rfc6750) and [HTTP authentication semantics](https://www.rfc-editor.org/rfc/rfc9110.html#section-11). RoomSense issues its own opaque credentials. There is no OAuth grant flow. See [OWASP REST security](https://cheatsheetseries.owasp.org/cheatsheets/REST_Security_Cheat_Sheet.html).
