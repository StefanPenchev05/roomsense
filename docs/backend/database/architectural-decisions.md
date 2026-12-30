# Architectural decisions

## Existing project choices

The [technology reference](../../technologies.md), [wire contract](../../contracts.md) and [deployment plan](../../deployment.md) select a Rust modular monolith, SQLx, PostgreSQL, brokered QoS 1 telemetry, REST clients and internal storage. This foundation targets PostgreSQL 17. The desktop simulates the system. There is no firmware implementation in this checkout to confirm installed sensors.

## Implemented design proposals

| Choice | Alternative considered | Consequence |
|---|---|---|
| One schema per domain | Independent databases | Local transactions and relational ownership checks, shared operational capacity |
| UUID business keys and small channel IDs | Expose mutable external names as keys | Stable history at the cost of wider joins |
| Half-open placement intervals with GiST exclusion | A current room column or application-only overlap check | Concurrent placements are checked in PostgreSQL, with one bundled extension |
| Narrow, weekly raw storage and a current projection | Wide readings or a time-series extension | Extra per-channel writes and maintenance, independent quality and channel evolution |
| Raw primary key includes message, device, channel and partition time | `(measured_at, id)` plus a separate channel uniqueness index | Three raw indexes suffice. Generated row number is a convenience, never a standalone foreign key |
| Permanent retry keys with exact provenance FKs | Remove retry keys alongside raw data | Prevents replay after expiry, requires a long-term storage decision |
| Drafts frozen on publication and self-contained run snapshots | Mutable settings and pointers into raw history | Additional storage protects auditability across policy and retention changes |
| Discrete positive intensity plus orientation | Rounded ratios or full matrices | Exact desktop choices and one canonical row per pair |
| UTC rollups and direct overlap queries | Retain only averages or a free/busy flag | Weighted recombination and explicit handling of uncertain data |

## Runtime decisions

- A shared SQLx pool limits concurrent sessions across all domains. The configuration starts conservatively and requires measurement under combined load.
- Generic services depend on domain-specific ports. Each write adapter owns its SQLx transaction. Separate read projections avoid loading aggregates for a directory or overview.
- Typed runtime queries and real database tests allow offline compilation. A compile-time migration manifest enforces exact history without granting schema changes to the runtime role.
- A configured but unavailable database leaves the process live and unready. Each new probe can establish recovery. An exact history check requires coordinated releases and a rollback plan.

## Approval needed before operations

- Confirm the physical channel roster, calibration, payload hash canonicalization, message ID bounds and uniqueness across reboots. Only v1 field definitions are seeded. Adding illuminance or particulate matter requires a contract change.
- Agree on accepted clock skew, late arrivals, projection freshness, device liveness, calendar freshness, tentative conflicts and handling of incomplete evidence.
- Approve safety standards, comfort curves, threshold operators in use, alert durations and AHP acceptance policy. No demonstration thresholds are installed.
- Select actual authentication and credential provisioning, lifetimes, digest formats, authorization rules, privileged database roles and backup access. Desktop role keys alone confer no database grants.
- Approve deletion, anonymization and restore objectives for every domain, including retry records and recommendation evidence. Raw 30 days, hourly one year and daily three years remain proposals. No scheduled deletion exists.

## Deferred work

Build authorized use cases on the existing repositories. Add authentication, a broker consumer that supplies validated envelopes and stable digests, rollup workers, policy validation, calendar imports, alert evaluation and the decision engine separately. Choose a maintenance owner for partition creation. Measure the combined workload on the Pi before committing to pool limits, storage capacity, BRIN or a replay cutoff. Review reliable downstream notification if a crash between commit and delivery must be recoverable.
