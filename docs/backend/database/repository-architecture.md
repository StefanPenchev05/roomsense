# Domain repositories · Lesson 23

RoomSense remains a modular monolith. [AppState](../../../backend/src/state.rs) owns the shared database and [Services](../../../backend/src/services.rs) composes the concrete adapters. An operation obtains `state.services()?`. Its service receives a repository through a generic parameter constrained by the inner port. No handler constructs a pool or runs business SQL.

```mermaid
flowchart LR
    Root["Services::new"] --> Adapter["PgUsers"]
    Root --> App["Accounts"]
    App --> Port["UserRepository"]
    App --> Model["User and AccountDetails"]
    Adapter --> Port
    Adapter --> Model
    Adapter --> PG[("Shared PgPool")]
```

The arrows show source dependencies or composition. The inner contract has no SQLx transaction or database-specific error. The production implementation satisfies the contract using async methods with Send futures. A service can use a different implementation without changing its domain. The [glossary](../../../GLOSSARY.md) defines the terms used across contexts.

## Write boundaries

An aggregate root protects changes that belong together. For example, an envelope owns its channels and the historical room belongs to the placement at observation. The write port commits that group through one adapter call. Separate persistence rows, DTOs and Rust domain values can change independently.

| Context and service | Contract and operation | Invariant and adapter |
|---|---|---|
| [Identity](../../../backend/src/domains/identity/application.rs) · `Accounts` | `UserRepository` creates a user with a role, finds a user by email or consumes a reset | [User](../../../backend/src/domains/identity/domain.rs) validates account details. [PgUsers](../../../backend/src/domains/identity/postgres.rs) maps status and keeps verifiers out of reads. |
| [Devices](../../../backend/src/domains/devices/application.rs) · `Placements` | `AssignmentRepository` loads the open deployment and replaces the expected revision | [Assignment](../../../backend/src/domains/devices/domain.rs) checks time bounds. [PgAssignments](../../../backend/src/domains/devices/postgres.rs) checks the expected row again while writing. |
| [Preferences](../../../backend/src/domains/preferences/application.rs) · `Profiles` | `ProfileRepository` renames a live profile or updates independent selections | [ProfileName and Selection](../../../backend/src/domains/preferences/domain.rs) describe edits. [PgProfiles](../../../backend/src/domains/preferences/postgres.rs) locks only this owner’s live headers. |
| [Telemetry](../../../backend/src/domains/telemetry/application.rs) · `Telemetry` | `MeasurementRepository` persists a validated envelope | [Envelope](../../../backend/src/domains/telemetry/domain.rs) rejects duplicate channels, nonfinite values and empty input. [PgMeasurements](../../../backend/src/domains/telemetry/postgres.rs) resolves placement and handles retries. |
| [Decision](../../../backend/src/domains/decision/application.rs) · `Recommendations` | `RecommendationRepository` saves a completed or failed evaluation with evidence | [RecommendationRun](../../../backend/src/domains/decision/domain.rs) checks ranks, reasons, duplicates and numeric ranges. [PgRecommendations](../../../backend/src/domains/decision/postgres.rs) stores the supplied outcome and snapshot atomically. |

Only the account service accepts a precomputed password verifier and token digest. Its validation covers storage shape. A future identity workflow must verify the caller, authorize role assignment, implement hashing and enforce credential policy. Profile edits concern names and selections. The engine remains responsible for complete version contents, mathematical consistency, scoring and comprehensive input evidence. APIs for these operations remain deliberately absent until authorization and product workflows are ready.

## Specialized reads

- [RoomDirectory](../../../backend/src/domains/rooms/mod.rs) loads active rooms and building codes using [PgRooms](../../../backend/src/domains/rooms/postgres.rs). Unknown capacity remains optional.
- [RoomReadings](../../../backend/src/domains/telemetry/application.rs) reads the latest projection through the original assignment. Apply freshness separately. Use historical storage for historical queries.
- [OpenAlerts](../../../backend/src/domains/alerts/mod.rs) uses [PgAlerts](../../../backend/src/domains/alerts/postgres.rs) to combine unresolved incidents, triggering severity and the requesting user’s acknowledgement.
- [CalendarReadings](../../../backend/src/domains/availability/mod.rs) uses [PgCalendars](../../../backend/src/domains/availability/postgres.rs) to return overlap and sync evidence per mapped calendar. An empty set, incomplete coverage or stale success cannot confirm availability. The caller chooses the freshness rule.

Read models select only relevant columns. They do not reconstruct mutable aggregates or persist free/busy or online flags. Cross-context reads use shared stable identifiers and schema-qualified joins. A placement may read a room and telemetry may read a placement. Writes stay within their owning schemas. No generic CRUD, cross-domain ownership transfer, HTTP persistence DTOs or distributed transactions are required.
