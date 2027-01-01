# Security configuration and verification

[Identity index](README.md) · [Example settings](../../../backend/.env.example) · [Typed validation](../../../backend/src/config/auth.rs)

## Proposed defaults

The server reads process configuration with dotenv fallback through [AppConfig::load](../../../backend/src/config/app_config.rs). Invalid costs, limits, provider modes and capture URLs abort startup. Use separate databases per environment. Production requires `ROOMSENSE_DATABASE_URL`. Keep the runtime password in a restricted environment or secret mount, separate from the migration owner's `DATABASE_URL`. Choose verified database TLS across untrusted networks and a trusted private origin behind the HTTPS edge. A production environment name by itself does not verify the network or database ACLs.

All settings in this table use the prefix `ROOMSENSE_AUTH_`. Values are unsigned integers. Durations use seconds.

| Suffix | Default | Accepted values and effect |
|---|---:|---|
| ARGON2_MEMORY_KIB | 19456 | 19456–65536 per job |
| ARGON2_ITERATIONS | 2 | 2–6 passes |
| ARGON2_PARALLELISM | 1 | 1–4 lanes |
| HASH_MAX_CONCURRENCY | 2 | 1–2 shared slots across hashing and verification |
| PASSWORD_MIN_LENGTH | 15 | 15–64 Unicode scalars, fixed maximum 1024 bytes |
| SESSION_SECS | 86400 | 300–2592000 absolute lifetime |
| MAX_SESSIONS | 10 | 1–50 active per account |
| ACTIVITY_SECS | 300 | 60 through session lifetime, no sliding expiry |
| CLEANUP_SECS | 3600 | 60–86400 between cleanup ticks |
| RESET_SECS | 900 | 60–3600 for a single-use link |
| LOGIN_LIMIT | 10 | 1–30 per normalized email, shared with current-password checks |
| RESET_LIMIT | 3 | 1–10 per email for requests and separately per token for completion |
| DEVICE_LIMIT | 120 | 1–600 per credential |

[Budget::admit](../../../backend/src/budget.rs) counts accepted attempts in independent 60-second fixed windows. Global ceilings are 120 login or change, 30 registration, 30 forgot, 30 completion and 3600 device authentications per process per window. Signup allows three attempts per normalized email. Entries contain randomized in-process fingerprints. A new key consumes global capacity before another key can be added. Restart resets counters. Instances do not share counters. Window boundaries permit short bursts. There is no permanent account lockout. A busy service returns 429 rather than queuing unlimited hash work.

The app ignores forwarded source and identity headers. An unvalidated forwarding chain or the common tunnel peer is a poor rate-limit key. Configure trusted source limits at the edge, including malformed requests and ordinary bearer traffic. Prevent direct origin access. For multiple processes, use coordinated budgets and measure hardware capacity.

`ROOMSENSE_EMAIL_PROVIDER` defaults to `disabled`. Unix development permits `capture` with a configured `ROOMSENSE_PASSWORD_RESET_BASE_URL`. Test mode captures in memory. Production rejects capture and unsupported adapters. The [recovery guide](password-reset.md) covers configuration and limitations. No sender, provider credential, Cloudflare secret or hardcoded administrator is needed in this repository.

## Verification from backend/

```sh
export SQLX_OFFLINE=true
cargo fmt --all -- --check
cargo clippy --locked --workspace --all-targets -- -D warnings
cargo check --locked --workspace --all-targets
cargo test --locked --workspace
cargo doc --locked --workspace --no-deps
tests/database/run.sh
cargo test --release --locked --lib measure_argon -- --nocapture
cargo audit
cargo deny check advisories
```

The pinned Rust toolchain is 1.96.1. The [CI job](../../../.github/workflows/backend.yml) runs formatting, Clippy, tests and the Docker suite. The opt-in database target runs inside the existing [runner](../../../backend/tests/database/run.sh). It creates isolated databases from template0 in a disposable PostgreSQL 17 container on a random loopback port with a fresh password. Never point it at a deployed database. For SQLx CLI dry run, apply, status and repeat, use the [isolated migration procedure](../database/migration-guide.md). No runtime migrations are executed by Axum.

| Evidence | What it checks |
|---|---|
| [Domain](../../../backend/src/domains/identity/domain.rs), [crypto](../../../backend/src/infrastructure/security.rs), [configuration](../../../backend/src/config/auth.rs) and [budgets](../../../backend/src/budget.rs) | Validation, expiry, ownership, work limits, salts, rehash policy, denial and window recovery |
| [Contract](../../../backend/tests/identity_contract.rs) | Generated operations against router, anonymous restrictions, schemas, header parsing and safe errors |
| [Database harness](../../../backend/tests/database.rs) | Checksum history, new install, repeat run and upgrading 0013 with an outstanding link |
| [Service and SQL](../../../backend/tests/database/identity.rs) | Duplicate signup, digest persistence, revocation, recovery rollback and competing links, device lifecycle, pending accounts and bootstrap |
| [Axum and PostgreSQL](../../../backend/tests/database/identity_http.rs) | End-to-end human workflows, same-token races, permissions, session ownership, abuse limits, dependency failure and test-only device probe |
| [Process tests](../../../backend/tests/shutdown.rs) | Drain, worker stop, connection closure and log redaction |

## Measurements and release decisions

`measure_argon_default_cost` warms the adapter with one hash and records 30 sequential release verifications, including blocking pool dispatch. An Apple M2 Pro run at default settings measured 13.77 ms median and 18.31 ms p95. This small host sample measures neither end-to-end throughput nor Raspberry Pi performance. Before accepting production costs, repeat on representative isolated Pi 4 hardware with release settings, test two simultaneous jobs alongside PostgreSQL and the expected background workload, and monitor peak memory, swap, throttling, latency and rejected work. Prefer reducing concurrency before considering changes to strength.

The lockfile adds RustCrypto Argon2 0.6 with PHC and zeroization, getrandom 0.4 and utoipa 5.5. Existing base64 0.22, SHA-2 0.10 and zeroize 1 are direct dependencies. UUID and chrono use Serde. No custom cryptographic primitive is implemented.

The initial review of the inherited lockfile reported [RUSTSEC-2026-0459](https://rustsec.org/advisories/RUSTSEC-2026-0459) for libsqlite3-sys and [RUSTSEC-2023-0071](https://rustsec.org/advisories/RUSTSEC-2023-0071) for rsa. Neither appears in `cargo tree --locked --target all` for this PostgreSQL feature set. [RUSTSEC-2026-0543](https://rustsec.org/advisories/RUSTSEC-2026-0543) applies to active chrono usage and has no in-place maintained upgrade reported by the scanner. Track a coordinated SQLx dependency and time-type migration across the eight domains. Keep scanner results visible. Recheck before enabling any additional database features.

Before deployment, approve registration and credential lifetimes, bootstrap controls, revocation policy, telemetry access, protected reset delivery, monitoring and incident response. Rehearse key rotation, backups, restore and revocation after restore. Verify runtime grants, network isolation and TLS on a nonproduction replica. No hardware connection, production deployment, real email delivery, frontend integration or live telemetry test is implied.
