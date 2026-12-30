# Partitioning and retention

## Weekly UTC maintenance

`telemetry.measurements` partitions by `RANGE (measured_at)`. A child named `measurements_YYYYMMDD` starts on that Monday at 00:00 UTC and ends just before the next Monday. Partition pruning uses the declared bounds independently of indexes. Filter directly with `measured_at >= start AND measured_at < finish`. PostgreSQL routes inserts to the right child and maintains its local indexes. Weekly partitions balance catalog size, late data and retirement granularity.

Migration 0007 provisions the previous week, this week and four future weeks based on database UTC time. Run the following as the maintenance owner ahead of ingestion, at least weekly and after lengthy downtime. Check the newest boundary in monitoring. The function uses invoker privileges and a per-week advisory transaction lock. Repeating an existing week with matching bounds does nothing. A conflicting table or overlapping partition fails loudly.

```sql
SELECT telemetry.ensure_measurement_week((now() AT TIME ZONE 'UTC')::date + 7 * n)
FROM generate_series(0, 4) AS weeks(n);

SET TIME ZONE 'UTC';
SELECT c.relname, pg_get_expr(c.relpartbound, c.oid) AS bounds
FROM pg_inherits i JOIN pg_class c ON c.oid = i.inhrelid
WHERE i.inhparent = 'telemetry.measurements'::regclass
ORDER BY c.relname;
```

Creating a child needs a strong parent lock. Use a short maintenance transaction with a lock timeout and retry away from busy ingestion. No pg_cron, automatic ingest-time DDL, catch-all partition or deletion job is installed. See [PostgreSQL partition maintenance](https://www.postgresql.org/docs/17/ddl-partitioning.html).

Delayed observations use their original time and assignment. Intake rejects observations later than the trusted server receipt time, even when the week exists. Authorize backfills separately. Without a matching child the insert fails. Roll back the entire envelope, alert the operator and retry only after review. An approved backfill can use `SELECT telemetry.ensure_measurement_week(DATE '2024-01-03')` for that week. Never recreate retired weeks automatically. An original key still in the registry always takes the duplicate path.

## Sizing

At one envelope per node every ten seconds and four channels per envelope, the design rate is 10 messages/s and 40 readings/s. That gives 864,000 messages and 3,456,000 readings per day, 24,192,000 readings per full week and 103,680,000 readings per 30 days. At 50 readings/s a day would produce 4,320,000 readings. At full coverage 50 rooms × four channels × 24 hours gives 4,800 hourly rows/day, plus 200 daily rows/day.

In the [local plan inspection](indexing-strategy.md#plan-inspection), `pg_relation_size` on the heap and three indexes summed to 23,445,504 bytes for 72,000 raw rows, and 6,766,592 bytes for 18,000 registry rows. The synthetic keys were `sample-1` through `sample-180` with 32-byte payload digests. That is roughly 326 bytes per sample and 376 per message. Extrapolation suggests about **31.4 GiB per 30 days of raw storage** and **110.4 GiB per year of retained registry entries**. These projections are sensitive to key length, page occupancy, duplicate timestamps, insertion order and churn. They exclude WAL, free space and visibility maps, backups, bloat, projections, snapshots and aggregates. They are neither a Pi benchmark nor a capacity guarantee.

Use durable storage with measured write endurance and room for backups, index maintenance and recovery. Monitor actual growth and free space well before production. Parent size alone omits raw child data.

```sql
SELECT pg_size_pretty(sum(pg_total_relation_size(relid))::bigint) AS raw_with_indexes
FROM pg_partition_tree('telemetry.measurements') WHERE isleaf;

SELECT pg_size_pretty(pg_total_relation_size('telemetry.ingested_messages')) AS registry;
```

## Retention requires approval

| Data | Proposal | Dependency before removal |
|---|---|---|
| Raw | 30 days | All affected UTC hours reconciled, including delayed samples |
| Hourly | One year | Affected days rebuilt, quality counters and coverage verified |
| Daily | Three years | Reporting and audit requirements reviewed |
| Retry keys | Keep indefinitely in this foundation | Separate approved replay prevention and migration before any expiry |
| Current readings and recommendation evidence | Independent lifecycle | Preserve latest origin and reproducible evaluation inputs |

The unpartitioned ledger is append-only. A missing raw partition never authorizes reuse of an old key. Both raw and latest rows also restrict deletion through origin FKs. If size becomes untenable, decide on durable tombstones or a provable per-device replay boundary that survives reboot and rejects clockless retries before expiring any keys. A received-time TTL alone cannot do this. Current storage growth requires explicit review before deployment.

## Controlled retirement procedure

1. Obtain policy approval, take and restore-test a protected backup and record a UTC cutoff plus lateness allowance. Check the candidate child’s **upper** bound is at or before that cutoff. Weekly granularity can keep almost seven extra days.
2. Pause affected backfills and coordinate ingestion. Verify rollup completeness against raw counts, sums and quality, and confirm completed recommendations contain self-contained snapshots. Aggregates cannot recover individual readings or exact ranking inputs.
3. In a maintenance window use `ALTER TABLE telemetry.measurements DETACH PARTITION telemetry.measurements_YYYYMMDD` with the reviewed child name and bounded lock wait. Verify remaining routing, reports and monitoring before committing. A detached table still consumes storage.
4. Keep the detached child through the agreed recovery period. Reattach with its original exact bounds if verification fails. Only after separate disposal authorization remove the specific detached child without CASCADE. Keep ledger rows and snapshots. No destructive operation is scheduled by the migrations.
