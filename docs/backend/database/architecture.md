# Database architecture

## Deployment boundary

The [system design](../../architecture.md) places PostgreSQL, the Tokio/Axum backend and Mosquitto on a Raspberry Pi 4 running ARM64 containers. Compose keeps the database on an internal network. Only the server and authorized maintenance processes need database access. Arduino nodes will send authenticated HTTPS envelopes to the gateway. MQTT is internal. The Flutter desktop uses REST. The [Cloudflare developer route](../../deployment.md) does not publish PostgreSQL.

PostgreSQL 17 supplies transactions, cross-schema foreign keys, native time partitions, GiST range lookups and JSONB. Using one database keeps message claims and their projections atomic and allows a recommendation to capture inventory, versions and readings from a consistent view. Separate databases would require coordinating those reads and writes across connections and would lose native cross-domain foreign keys. Schemas give names and grant boundaries within the same database. They still share CPU, storage, WAL, vacuum and failure recovery.

| Schema | Tables | Owns and connects |
|---|---:|---|
| `identity` | 5 | Accounts, roles, membership, sessions and recovery |
| `rooms` | 4 | Building directory, durable room keys and facility inventory |
| `devices` | 4 | Sensor credentials, activity and dated placements in rooms |
| `telemetry` | 6 | Channel definitions, retry ledger, raw observations, current projection and two rollups |
| `preferences` | 8 | User-owned profiles, frozen requirements and pairwise choices |
| `decision` | 8 | Independent comfort and safety revisions, evaluation evidence and normalized results |
| `alerts` | 4 | Rule families, immutable thresholds, incidents and personal acknowledgements |
| `availability` | 4 | Calendar sources, room mappings, reservations and import coverage |

SQLx is a runtime dependency in [Cargo.toml](../../../backend/Cargo.toml). The [shared connection pool](connection-pooling.md) serves [domain adapters](repository-architecture.md). The Tokio integration tests use `Migrator::new` with the same files as the CLI. The server checks its embedded manifest at startup and on [readiness probes](database-lifecycle.md). Only deployment and isolated tests apply migrations. The migration history lives in `public._sqlx_migrations` under the default search path.

## Capacity envelope

Design for 50 rooms, 100 nodes, four readings every ten seconds per node, 40 readings/s normally, 50/s sustained capacity and 20 active users. The standard API goal is p95 at most 500 ms. Recommendation p95 should stay within one second. These targets await hardware tests. Use the small latest projection for overview and ranking, bounded raw history for drill-down and additive hourly or daily summaries for charts.

On the Pi, allow memory for Mosquitto, the application and the OS page cache. Size pool concurrency and per-query memory together. Keep transactions short, batch each envelope and bound exports. Measure SSD write endurance, WAL rate, checkpoint stalls, free space and autovacuum lag, especially on the frequently updated current tables. See [sizing](partitioning-and-retention.md#sizing).

## Teacher profiles and AHP

A user can select different active and default rows. To switch, the adapter locks the owner’s live profile rows in ID order, clears the former flag and sets the new one in the same transaction, restricting every update by owner. Archive by clearing both flags and setting `archived_at`. Select a fallback in the same transaction when needed. For duplication, create a new profile and copy all selected version rows into a new draft owned by the same user. The latest published version by version number supplies that profile's settings.

The model follows [TeachingProfile](../../../desktop/lib/features/teaching/domain/teaching_profile.dart). Store students and seats on the version, optional upper-only targets for sound and CO₂, ranges for temperature and humidity, and facility rows for both accessibility and equipment. A single importance per item prevents contradictory choices. A location can carry a building, free text or both. A scheduled class occupies `[starts_at − setup, starts_at + duration)`. An absent start represents an unscheduled preference.

[Priorities](../../../desktop/lib/features/teaching/domain/priorities.dart) uses choices from −4 to 4. In ascending channel ID order store `strength = 1 + 2 × abs(choice)` and `favor_second = choice < 0`. Swap the direction if the source pair arrives reversed. Equal importance has a single encoding of 1 and false. For i < j, set A[i,j] to strength when the first is favoured and to its reciprocal otherwise. Set A[j,i] to 1/A[i,j] and A[i,i] to 1. Four criteria require six rows. In general store n(n−1)/2. The future engine checks completeness and consistency before publication.

## Replaying a decision

Use a consistent read snapshot for the evaluation. Capture the precise teacher, comfort, mandatory safety and algorithm revisions and evaluation instant. Safety checks run independently of preference flexibility. Store the terminal run, one candidate result per room, criterion terms where available and a versioned input snapshot in one transaction. Excluded rooms have reasons and null rank and score. Resolve ties deterministically before assigning distinct ranks.

Snapshot format 1 requires arrays named `rooms`, `measurements` and `availability`. Include room IDs and labels, seats, facilities, channel units, device and message IDs, values or explicit nulls, observation and reception times, quality, calendar windows, reservations or unknown status, sync freshness and evaluation policy. Include the request interval, setup and policy overrides as additional fields. Copy any mutable lookup labels needed for explanation. Store no tokens or unnecessary attendee data. Keep the matching engine release and snapshot reader available. Database checks cover the outer shape. The adapter requires a snapshot for every saved run. The future engine must verify full evidence coverage. Replaying must never depend on raw partitions or current room labels.

## Calendar coverage

A source identifies one provider account. Its calendar keys scope occurrence IDs, including provider-specific recurrence identifiers. Upsert changes by `(calendar_id, external_event_id)`, ignore obsolete revisions using provider ordering and retain cancellations with their original interval. Apply changes and advance the cursor and coverage atomically. Preserve the last successful cursor on failure and record a sanitized error. On invalid cursors, rebuild verified coverage before trusting the calendar again.

Only infer free time when all required calendars are mapped, healthy, fresh under the chosen policy and cover the entire requested window. Missing state, failed imports, stale results or coverage gaps mean unknown. Treat confirmed conflicts as busy and handle tentative reservations according to policy. Use [half-open overlap queries](indexing-strategy.md) so adjacent reservations are compatible. No calendar rows by itself proves nothing about availability.
