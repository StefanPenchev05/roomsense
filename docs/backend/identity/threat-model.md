# Identity and device authentication threat model

## Overview

RoomSense runs an Axum API and cleanup loop in one process. It delegates authentication and authorization to Rust services sharing PostgreSQL. This assessment covers identity and device access, including the operator workflow. It combines independent source mapping with local synthetic tests. It supplies no evidence of deployed network controls. References below are repository-relative.

| Component | Responsibility and evidence |
|---|---|
| Server | Bind configured HTTP socket and start cleanup. Readiness failure warns and does not close the listener. `backend/src/main.rs:40-65` |
| Router | Unauthenticated health and specification, public authentication, protected account, administration and credential routes. `backend/src/app.rs:12-20`, `backend/src/api/identity.rs:25-51` |
| Application | Select concrete security adapters, environments and budgets. `backend/src/services.rs:41-85` |
| PostgreSQL | Account, grant, verifier and digest constraints. Separate device registry. `backend/migrations/0002_create_identity_tables.sql:1-80`, `backend/migrations/0004_create_device_tables.sql:1-31` |
| Future gateway | Bind authenticated serial to supplied data before internal MQTT. Existing persistence accepts an already trusted transmission. `backend/src/domains/telemetry/application.rs:36-40` |

```mermaid
flowchart LR
    subgraph Untrusted
        Flutter[Desktop]
        Node[Arduino]
        Internet[Other callers]
    end
    subgraph Edge
        CF[Planned HTTPS and Cloudflare policy]
    end
    subgraph Private
        API[Axum]
        Auth[Identity]
        Devices[Device access]
        DB[(PostgreSQL)]
        Broker[Future internal MQTT]
        Worker[Future worker]
    end
    Flutter -.-> CF
    Internet -.-> CF
    Node -.-> CF
    CF -.-> API
    API --> Auth
    API --> Devices
    Auth --> DB
    Devices --> DB
    Auth -.-> Mail[Unselected mail provider]
    API -.-> Broker
    Broker -.-> Worker
    Worker -.-> DB
    Operator[Maintenance operator] --> DB
```

| Deployment or workflow | Resource or capability | Configuration and precedence | Safe effective value or location | Readers, writers, or recipients | Enforcing control | Evidence or unknowns |
|---|---|---|---|---|---|---|
| Executable | Listener | Environment with dotenv fallback, SERVER_HOST and SERVER_PORT | Configured plain HTTP socket | Reachable clients | Restricted network and upstream TLS required | `backend/src/config/app_config.rs:27-51`, `backend/src/main.rs:40-65`. Actual exposure unknown |
| Configured instance | SQLx runtime access | ROOMSENSE_DATABASE_URL and pool settings | Private DB, default 1–5 connections, acquire 2 s, statement 15 s, lock 5 s | Adapters and worker | Validated URL, statement logging off, operator grants | `backend/src/infrastructure/database/mod.rs:38-57`. Grants, TLS and isolation need deployment verification |
| Unconfigured development or test | Service availability | No URL | No database services | API client | Typed 503 on service access | `backend/src/state.rs:29-50` |
| Migrations | DDL | Operator DATABASE_URL, CLI without dotenv | Migration history and eight schemas | Separate migration role | Runtime manifest is read-only | `backend/src/infrastructure/database/migrations.rs:6-21`, `docs/backend/database/migration-guide.md:37-44` |
| Bootstrap | First administrator | Operator-selected session setting | Verified pending viewer UUID | Maintenance role | Locks, viewer and no-admin checks | `backend/ops/bootstrap-administrator.sql:3-24` |
| Production | Registration | Production environment | Pending viewer | Applicant and administrator | Fixed role and approval | `backend/src/services.rs:70-74`, `backend/src/domains/identity/application/sessions.rs:57-69` |
| Development and test | Registration | Nonproduction environment | Active viewer | Applicant | Separate data and network required | `backend/src/services.rs:70-74` |
| All database-backed modes | Password verification | Validated auth cost | Argon2id PHC in identity.users | Password adapter, PostgreSQL | Salt, bounded PHC and blocking permits | `backend/src/infrastructure/security.rs:53-113` |
| Login | Human sessions | Configured TTL and cap | One raw response, digest in identity.sessions | User client and server | Active user, purpose, expiry, revocation | `backend/src/domains/identity/postgres/sessions.rs:106-171` |
| Account administration | Directory, status and role | Live grants and session | Other account for mutations | Administrator | Self-denial and locked recheck | `backend/src/domains/identity/application/management.rs:87-119`, `backend/src/domains/identity/postgres/sessions.rs:210-233` |
| Production and default development | Recovery initiation | Provider absent or disabled | No link, valid requests get 503 within budget | Requester | No configured page, production rejects capture | `backend/src/config/auth.rs:56-78` |
| Unix development | Local mail | capture and trusted HTTPS base | Working directory `.reset-mail/` containing recipient and link | Local operator | Owner permissions, exclusive creation | `backend/src/infrastructure/email.rs:41-64`. Protect parent and purge files |
| Test | Simulated mail | Test mode overrides disabled | Latest link in memory for example.test | Test code | Single slot, no HTTP reader | `backend/src/services.rs:43-54`, `backend/src/infrastructure/email.rs:23-35` |
| Completion | Reset verifier | Default 900 seconds, independent of provider | Digest in identity.password_reset_tokens | Identity and PostgreSQL | Conditional claim and revocation | `backend/src/domains/identity/postgres.rs:79-107` |
| Device credential administration | Individual machine secret | Optional lifetime on issue | Raw returned once, digest under devices | Issuing administrator, board and backend | Authorization and locked rotation | `backend/src/api/identity.rs:246-290`, `backend/src/domains/devices/postgres.rs:149-177` |
| Deactivation | Disable node | Operator or administrator | Registry inactive and all secrets revoked | Authorized human | Fresh human and device locks | `backend/src/domains/devices/postgres.rs:180-201` |
| Future device endpoint | Machine authority | Device bearer only | Internal UUID and external serial | Gateway | Active registry and validity check | `backend/src/domains/devices/postgres.rs:134-148`, `backend/src/domains/devices/domain.rs:63-93`. No production device handler |
| Diagnostics | Security events | RUST_LOG overrides application filter | Process output with route templates and event IDs | Log readers | Driver and transport target exclusions | `backend/src/observability/tracing.rs:28-47`, `backend/src/middleware/request_logging.rs:24-40` |

## Threat model, trust boundaries, and assumptions

Protect plaintext credentials in transit and memory, password hashes, bearer and reset tokens, device credentials, account names and emails, membership integrity, administrator permissions, database login secrets, future email-provider and Cloudflare credentials, and scarce Pi memory and connection capacity.

A reachable caller controls JSON, paths, query strings, headers and timing. A signed-in viewer can name foreign UUIDs. An operator can disrupt a device through authorized deactivation. A stolen bearer permits replay within its scope. A compromised board can lie about its own readings. Database ownership, access to a capture directory, an administrator login and control of the TLS edge are separate privileges. No internet reachability or existing compromise is assumed.

The project requires verified HTTPS from devices and internal-only MQTT. Earlier architecture material described direct MQTT. The [updated design](../../architecture.md) supersedes that path. The current documented Cloudflare route is SSH-only (`docs/deployment.md:151-159`). A restricted listener, origin TLS or isolated last hop, broker ACLs, device hostname and proxy access policy remain deployment decisions. No Cloudflare header authenticates a RoomSense account. The application cannot enforce client storage or TLS termination remotely.

Registration normalizes ASCII mailboxes even though PostgreSQL preserves supplied spelling. Activation does not verify address ownership. The precomputed-verifier `Accounts` facade is trusted persistence code (`backend/src/domains/identity/application.rs:29-68`), never an HTTP input contract. Treat new callers as security-sensitive. Keep runtime database access separate from maintenance. Restore procedures must revoke stale secrets and avoid rolling back account disables.

## Attack surface, mitigations, and attacker stories

These are STRIDE scenarios and control assessments, not confirmed incidents. S denotes spoofing, T tampering, R repudiation, I information disclosure, D denial of service and E elevation of privilege.

| Priority | Scenario and capability gain | Prerequisites | Impact | Existing controls | Mitigation | Evidence |
|---|---|---|---|---|---|---|
| High S/E | Credential stuffing or brute force yields a real session | Reachable login and a correct guess | Account takeover | Dummy work, password policy, per-email and global budgets | Edge source controls, compromised-password screening and MFA | `backend/src/domains/identity/application/sessions.rs:82-123` |
| High S/I | Stolen or replayed session, including after elevation | Exposed valid bearer | User or administrator authority | 256-bit randomness counters guessing, digest-only storage, expiry, current status and revocation | OS vault, TLS, reauthenticate before elevation, revoke on compromise | `backend/src/infrastructure/security.rs:18-43`, `backend/src/domains/identity/postgres/sessions.rs:150-193` |
| High T/E | Mass assignment, cross-user access or role escalation | Authenticated lower role or signup | Unauthorized writes or directory reads | Strict DTOs, fixed viewer, per-operation permission and owner predicates | Extend regression tests with each new operation | `backend/src/api/dto.rs:10-94`, `backend/src/domains/identity/domain.rs:159-173` |
| High T/E | Reuse a reset link or race simultaneous claims | One or more valid links | Password replacement after another reset | Owner lock, conditional claim, invalidate siblings and sessions atomically | Preserve lock order in future writers, monitor recovery events | `backend/src/domains/identity/postgres.rs:79-107` |
| High T/S | Revocation races with login or privileged mutation | Concurrent valid proof and revocation | Stale privileged action | Verifier comparison, ordered row locks and live recheck | Accept in-flight reads only under documented snapshot policy | `backend/src/domains/identity/postgres/sessions.rs:106-143`, `backend/src/domains/identity/postgres/sessions.rs:210-233` |
| High S/T | Device impersonation, reused fleet secret or forged serial | Captured board secret and future route | False telemetry for one or more rooms | Independent issuance, separate token purpose and exact serial helper | Commission individually, use protected storage and enforce helper before broker publish | `backend/src/domains/devices/application.rs:77-120`, `backend/src/domains/devices/domain.rs:63-93` |
| High T/E | SQL injection changes a grant or password | Malicious input reaches SQL | Data or authority compromise | Bound values, static SQL fragments and typed UUIDs | Keep database grants narrow, review new dynamic fragments | `backend/src/domains/identity/postgres/management.rs:52-91` |
| High I/S | Capture file, recovery URL or future mail secret leaks | Privileged local reader, compromised mailbox or provider | Reset takeover | Explicit local mode, HTTPS origin, fragment and short-lived digest | Isolate environments, remove captures, monitor provider and protect reset page | `backend/src/config/auth.rs:56-78`, `backend/src/domains/identity/application/recovery.rs:22-68` |
| High S/E | Forged proxy headers or bypass of production access policy | Reachable origin or incorrect tunnel route | Direct untrusted traffic, possible plaintext interception | Bearer authentication ignores forwarded identity, production rejects development capture | Restrict origin to trusted proxy, deny public PostgreSQL and MQTT, protect tunnel credentials | `backend/src/api/authentication.rs:20-50`, `docs/deployment.md:151-159` |
| Medium D | Distributed hash requests exhaust CPU, memory or quota | Reachable authentication endpoints | Temporary login denial | 16 KiB extraction, 1024-byte secrets, bounded jobs, capped windows | Monitor 429 and 503, benchmark Pi, coordinate limits across replicas | `backend/src/api/identity.rs:25-51`, `backend/src/budget.rs:36-53`, `backend/src/services.rs:63-83` |
| Medium I | Enumeration through duplicate signup, response timing or recovery | Repeated requests | Membership disclosure | Generic login and forgot responses, dummy work and rate budgets | Review 409 trade-off, uniform asynchronous provider handling and applicant verification | `backend/src/api/error.rs:183-205`, `backend/src/infrastructure/security.rs:122-134` |
| Medium I/R | Accidental log exposure or denial of a privileged action | Log access or missing audit retention | Secret disclosure or poor attribution | No raw path, token or body logging, structured actor and target events | Restrict log readers, centralize tamper-resistant retention, redact proxy logs and backups | `backend/src/middleware/request_logging.rs:24-40`, `backend/src/observability/tracing.rs:28-47` |
| Medium D/T | Stale database restored or dependency unavailable | Operator restore, loss of pool or incompatible schema | Revived credentials or lost availability | Readiness, typed failures and expiring records | Gate traffic on readiness and revoke restored sessions, links and machine secrets before reopening | `backend/src/main.rs:40-49`, `backend/src/infrastructure/database/migrations.rs:6-21` |

## Severity calibration

- **Critical** would mean untrusted administrator creation or a fleet-wide reusable provisioning secret with reachable ingestion. A supervised maintenance role exercising bootstrap is an expected privileged operation.
- **High** includes takeover of a real account through a stolen link, an unauthorized role change or accepting a foreign device identity. A failed 401 or 403 provides no such capability.
- **Medium** includes meaningful membership enumeration or reproducible sustained login exhaustion. An isolated 429 is expected throttling. Loss of control across a critical deployment can raise severity.
- **Low** includes minor metadata exposure without personal data, reusable secrets or a privilege change. Public documentation of the bearer prefix does not reduce its random entropy.

Confidence is highest for local authorization, SQL transactions and synthetic HTTP cases. Host isolation, operator verification, real provider security, firmware storage and actual edge exposure need separate evidence. See [operations](operations.md) for checks and remaining release decisions.
