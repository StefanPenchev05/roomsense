# Telemetry storage

## One envelope, several rows

The [v1 contract](../../contracts.md) sends a wide message. A wide database row could avoid repeating identifiers but would require a column and quality convention per sensor. Here a message owns one registry row and at most one narrow raw row per channel. This supports partial readings, different sensor mixes and indexed channel history. It increases row and index counts. The desktop [Metric](../../../desktop/lib/features/telemetry/domain/environment.dart) order matches the seeded small integers.

| ID | Wire key | Canonical unit | Physical range check |
|---:|---|---|---|
| 1 | `temperature_c` | °C | At least −273.15 |
| 2 | `humidity_pct` | % relative humidity | 0 through 100 |
| 3 | `co2_ppm` | ppm | 0 through 1,000,000 |
| 4 | `sound_dba` | dBA | Finite calibrated values only |

These are vocabulary entries. Verify the actual device capabilities and calibration separately. Raw microphone ADC values cannot be treated as dBA. The limits express physical domains only. Manage the type catalog as stable reference data. Changing a bound does not revalidate history.

The planned gateway must match the authenticated registry serial to wire `device_id` before internal publication under the registered UUID. Require a device-scoped `message_id` stable across retries and unique across boots. Normalize observed time into `measured_at`. If absent, copy initial `received_at` and set `time_source = 'server'`. `persisted_at` records insert wall time, which precedes transaction commit. The assignment covers the effective observation instant regardless of delivery order.

## Ingestion transaction

[Telemetry::record](../../../backend/src/domains/telemetry/application.rs) and [PgMeasurements::persist](../../../backend/src/domains/telemetry/postgres.rs) implement the storage portion below. The caller supplies the authenticated device UUID, decoded samples, payload digest and timing. MQTT delivery, digest canonicalization and downstream notification remain outside the persistence layer. The SQL examples show the individual operations. The adapter resolves assignment in the claim statement and batches raw and latest writes with a CTE.

```mermaid
sequenceDiagram
    participant Node as Arduino
    participant Gateway as Future HTTPS gateway
    participant Broker as Mosquitto
    participant Worker as Rust consumer
    participant DB as PostgreSQL
    participant Readers as Downstream components
    Node->>Gateway: HTTPS with individual device credential
    Gateway->>Broker: Authenticated identity, PUBLISH QoS 1
    Broker-->>Gateway: PUBACK for publisher hop
    Broker->>Worker: Deliver envelope, possibly again
    Worker->>Worker: Authenticate, validate and hash stable wire content
    Worker->>DB: BEGIN and resolve placement at observation
    Worker->>DB: INSERT message ON CONFLICT DO NOTHING RETURNING room_id
    alt Key already claimed
        Worker->>DB: Read original digest in a new statement
        DB-->>Worker: Stored digest
        Worker->>Worker: Classify identical retry or conflicting reuse
        Worker->>DB: End transaction without changing samples
    else New key
        Worker->>DB: Insert validated narrow rows in a batch
        Worker->>DB: Conditionally advance latest rows from inserted samples
        alt All writes succeeded
            Worker->>DB: COMMIT
            DB-->>Worker: Commit succeeded
            Worker-->>Readers: Notify after commit
        else Invalid sample or unavailable partition
            Worker->>DB: ROLLBACK entire envelope
            Worker->>Worker: Report, quarantine or retry by error class
        end
    end
```

An HTTP 202 response only signals acceptance for processing. MQTT PUBACK is hop-specific and covers the MQTT exchange. Only a successful PostgreSQL commit confirms persistence under the configured durability settings. If the consumer library allows manual acknowledgement, align it with commit or verified duplicate handling. Automatic early acknowledgement needs a separate recovery strategy. A crash after commit can lose a notification. Downstream work that needs guaranteed delivery requires an additional design.

Use READ COMMITTED and bind values. Compute a digest over deterministic original content, including the schema version and presence or absence of the device clock. Exclude transport flags, server receipt time and assignment lookup results. Agree the encoding before shipping. A retry of a clockless envelope must compare equal even if received later. A preliminary key lookup can recognize old retries before validating current enrollment or resolving an expired source interval, after authentication.

```sql
INSERT INTO telemetry.ingested_messages
    (device_id, message_id, assignment_id, room_id, schema_version, payload_hash,
     measured_at, time_source, received_at)
VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9)
ON CONFLICT DO NOTHING
RETURNING room_id;

-- If no row was returned, use a separate statement so it sees a concurrent winner.
SELECT schema_version, payload_hash FROM telemetry.ingested_messages
WHERE device_id = $1 AND message_id = $2;
```

The conflict clause covers both unique indexes. Two identical deliveries can race on the full origin key even when the primary key is the intended retry key. Both indexes include the device and message ID. If the assignment lookup and the subsequent retry lookup both miss, the adapter returns an invalid reference.

Equal schema version and digest mean acknowledge the retry without re-inserting, refreshing projections or notifying again. A different version or digest means reject and report conflicting key reuse. If commit outcome was lost, retry the same key. The winner must insert every intended channel and projection on the same connection in the same transaction. The schema enforces uniqueness and provenance. It cannot require a caller to supply the complete channel set. The [rollback test](../../../backend/tests/database.rs) fails a later sample after the registry, raw and current rows have all been written.

## Time, quality and assignment integrity

The deployment check takes a shared row lock once per new envelope. An assignment cannot change device, room or start. It may close only after all linked observations. Serialize edits with intake at the default READ COMMITTED level. The full message origin is unique. Both sample tables reference it using device, observation time, room, message key and reception time. This fixes the partition key for a retry. The raw primary key includes that time as required for [partitioned uniqueness](https://www.postgresql.org/docs/17/ddl-partitioning.html). The identity number can have gaps and plays no role in deduplication.

Reject malformed input and unsupported schemas at the boundary. For an expected but absent reading store `missing` and NULL. A recognized sensor failure can carry `invalid` and NULL. Unsupported channels need no row. Only `valid` accepts a finite number within the configured physical bounds. Zero remains a real reading. At evaluation compare effective sample time with the evaluation instant and the selected freshness threshold. Do not update stored quality as time passes. The caller must supply a trusted server receipt time. The envelope rejects any device observation later than receipt before claiming a key, even within an existing partition. This preserves current readings and keeps future timestamps from blocking placement changes. A device with clock skew must be resynchronized or its message held upstream for review.

## Latest projection and moves

For each just-inserted sample use [atomic ON CONFLICT](https://www.postgresql.org/docs/17/sql-insert.html). Copy values from the inserted rows. A single batch must contain at most one candidate per device/channel. If batching more than one message, select the greatest tuple per key first.

```sql
INSERT INTO telemetry.latest_measurements AS current_sample
    (device_id, measurement_type_id, room_id, message_id, value, quality, measured_at, received_at)
VALUES ($1,$2,$3,$4,$5,$6,$7,$8)
ON CONFLICT (device_id, measurement_type_id) DO UPDATE SET
    (room_id, message_id, value, quality, measured_at, received_at) =
    (excluded.room_id, excluded.message_id, excluded.value, excluded.quality,
     excluded.measured_at, excluded.received_at)
WHERE (excluded.measured_at, excluded.message_id)
    > (current_sample.measured_at, current_sample.message_id);
```

The bytewise `C` ordering of message IDs breaks equal-time ties deterministically. It expresses no firmware sequence semantics. Newer missing or invalid observations supersede older valid ones. Retain the prior room key on history. End the old assignment at the move instant and insert a new one in the same transaction. A projection still belonging to a former placement must be hidden until a sample from the new deployment arrives. Check the original assignment ID even if the device returns to the same room.

```sql
SELECT l.*
FROM telemetry.latest_measurements l
JOIN telemetry.ingested_messages m USING (device_id, message_id)
JOIN devices.device_assignments a ON a.id = m.assignment_id
JOIN devices.devices d ON d.id = l.device_id
JOIN rooms.rooms r ON r.id = l.room_id
WHERE l.room_id = $1 AND r.archived_at IS NULL AND d.status = 'active'
  AND tstzrange(a.assigned_from, a.assigned_until, '[)') @> $2::timestamptz
  AND l.measured_at <= $2;
```

This is a current-view query. For past evaluations use historical observations or frozen snapshots. Apply activity and sample freshness separately. The telemetry adapter leaves device activity to the devices domain. A future monitoring operation should update device timestamps monotonically so delayed packets cannot move last contact backwards.

## Aggregation

Group by historical room, channel and `date_trunc('hour', measured_at, 'UTC')`. Use `count(value)` for valid samples, `min(value)`, `max(value)` and `sum(value)`. Count missing and invalid rows separately. In empty or entirely invalid buckets store null statistics and zero valid count. Recompute affected hours from raw data on late arrivals, then replace affected UTC days from complete hours. Idempotent replacement avoids double-counting worker retries.

Across hours or devices the mean is `sum(value_sum) / nullif(sum(sample_count), 0)`. Combine minima with MIN and maxima with MAX. This weights samples equally. A faster device contributes more than a slower one. Equal weighting per device or time requires different intermediate data. Explicit quality counters cannot measure an absent message. Estimate coverage separately from expected channels, cadence and assignments. Persist the chosen device combination rule in recommendation evidence.
