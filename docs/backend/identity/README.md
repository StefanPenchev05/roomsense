# Identity and Access

[Engineering reference](../../README.md) · [PostgreSQL](../database/README.md) · [Backend source](../../../backend/src) · [Firmware handoff](firmware-authentication-contract.md)

The Rust monolith authenticates people with passwords and PostgreSQL sessions. Each registered Arduino has its own bearer credential. A human with permission administers device credentials. The device principal is available to the planned HTTPS gateway. No production telemetry handler or email sender is mounted.

| Question | Engineering guide |
|---|---|
| Which layer owns each decision and lock? | [Architecture and transactions](architecture.md) |
| What happens during registration, login and revocation? | [Passwords and sessions](authentication.md) |
| How are users approved and the first administrator provisioned? | [Account management and authorization](authorization.md) |
| How can a developer exercise recovery safely? | [Recovery](password-reset.md) |
| Which endpoints and errors should clients handle? | [Axum and OpenAPI](api-contracts.md) |
| What should a board store, transmit and retry? | [Firmware contract](firmware-authentication-contract.md) |
| Which risks remain? | [STRIDE threat model](threat-model.md) |
| How do I configure, test and operate this? | [Security settings and verification](operations.md) |

## Implementation map

Paths in the table are relative to [backend/src](../../../backend/src). `identity/` and `devices/` abbreviate the corresponding folders under `domains/`. Test references resolve under [backend/tests](../../../backend/tests) or in the named source module. Commits identify the implementation and regression milestones.

| Lesson | Implementation | Source files | Tests | Documentation | Commits |
|---|---|---|---|---|---|
| 27 | Account status, session and device principals | `identity/domain.rs`, `devices/domain.rs` | `policy_tests`, `credential_tests` | [Architecture](architecture.md) | `6497cac` |
| 28 | Salted PHC, work bounds, upgrade policy | `infrastructure/security.rs`, `config/auth.rs` | `salts_verification_rehash_and_bounded_admission`, `measure_argon_default_cost` | [Password policy](authentication.md) | `d3ee45c`, `34e1b57` |
| 29 | Viewer registration and login | `identity/application/sessions.rs`, `identity/postgres.rs` | `database/identity.rs`, `database/identity_http.rs` | [Registration](authentication.md) | `d8c033c` |
| 30 | Opaque sessions, eviction and cleanup | `identity/postgres/sessions.rs`, `lifecycle/worker.rs` | `register_login_revocation_activity_and_cleanup` | [Session lifecycle](authentication.md) | `d8c033c` |
| 31 | Scoped permissions, administration, bootstrap | `identity/domain.rs`, `identity/application/management.rs`, [bootstrap SQL](../../../backend/ops/bootstrap-administrator.sql) | `policy_tests`, `production_policy_has_no_capture_or_public_elevation_and_bootstraps_once` | [RBAC](authorization.md) | `6497cac`, `f3b61eb`, `34e1b57` |
| 32 | Extractors, middleware and error mapping | `api/authentication.rs`, `api/error.rs`, `api/identity.rs` | `identity_contract.rs` | [HTTP](api-contracts.md) | `0e2a81b` |
| 33 | Profile, password change, recovery and capture | `identity/application/{management,recovery}.rs`, `identity/postgres/management.rs`, `infrastructure/email.rs` | `recovery_is_atomic_even_across_different_links_and_late_failure`, `generic_recovery_concurrent_claim_expiry_and_limits` | [Recovery](password-reset.md) | `f3b61eb`, `f968948` |
| 34 | Device issuance, rotation, authentication and deactivation | `devices/{domain,application,postgres}.rs`, `api/authentication.rs` | `device_rotation_checks_live_admin_grant_and_registry_state`, `live_roles_device_separation_and_deactivation` | [Device contract](firmware-authentication-contract.md) | `d84c459`, `0e2a81b`, `f968948` |
| 35 | Request budgets, log protection and STRIDE | `budget.rs`, `observability/tracing.rs`, `middleware/request_logging.rs` | `budgets_are_scoped_by_operation_and_normalized_identity`, `shutdown.rs` | [Threat model](threat-model.md) | `d8c033c`, `0e2a81b`, `34e1b57` |
| 36 | DTOs, contract and PostgreSQL regressions | `api/dto.rs`, `api/openapi.rs` | `identity_contract.rs`, `database.rs`, `database/identity*.rs` | [Verification](operations.md) | `0e2a81b`, `f968948`, `34e1b57` |
