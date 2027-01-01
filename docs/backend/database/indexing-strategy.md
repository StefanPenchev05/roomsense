# Indexing strategy

## Read paths and write budget

PostgreSQL builds a unique B-tree for each primary key and ordinary UNIQUE constraint. The assignment exclusion builds a GiST index. Foreign keys do not automatically index the referencing side. There is no separate duplicate index for a key or for its leading columns. The wider unique keys on messages, profiles and profile versions are deliberate. PostgreSQL needs an exact unique target for the composite foreign keys that bind provenance and ownership.

A B-tree keeps keys ordered for equality, range and ordered scans. With a composite B-tree the most selective range usually comes from equality on the leftmost columns followed by a bound on the next column. For example, the room history index supports a room alone or a room plus channel and time range. It cannot efficiently isolate one channel across all rooms. The device index handles the corresponding device query. Use explicit time bounds so PostgreSQL can prune partitions.

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT measured_at, value, quality
FROM telemetry.measurements
WHERE room_id = '00000000-0000-0000-0000-000000000011'
  AND measurement_type_id = 1
  AND measured_at >= '2024-01-01 00:00Z' AND measured_at < '2024-01-02 00:00Z'
ORDER BY measured_at DESC LIMIT 20;
```

GiST can combine UUID equality from `btree_gist` with interval overlap. A partial index maintains only rows matching a predicate. Use that predicate in the query so the planner can prove applicability. For calendars this example only answers whether an event conflicts. [Coverage and freshness](architecture.md#calendar-coverage) are separate requirements.

```sql
SELECT EXISTS (
    SELECT FROM availability.calendar_events
    WHERE calendar_id = '00000000-0000-0000-0000-000000000021'
      AND status <> 'cancelled'
      AND tstzrange(starts_at, ends_at, '[)') &&
          tstzrange('2024-01-01 10:00Z', '2024-01-01 11:00Z', '[)')
);

SELECT id FROM rooms.rooms
WHERE building_id = '00000000-0000-0000-0000-000000000031'
  AND archived_at IS NULL ORDER BY code;
```

At 50 rooms the existing building/code key and a small scan suffice. No extra active-room index. Leave last contact, projected sample time, counters, severity and JSONB unindexed until a query warrants them. Restrict destructive parent operations. Checking deletion of an assignment by ID alone can scan a large message registry. Close assignments in place.

A BRIN index would summarize page ranges cheaply, but still needs heap rechecks. Weekly pruning already removes irrelevant weeks. Broad scans of almost every row in one week may favour sequential I/O, and late batches reduce physical time correlation. Prefer rollups for long histories. Before adding BRIN, measure `pg_stats.correlation` on real children and compare buffers for selective, channel-independent sub-week windows with representative late arrivals. See [PostgreSQL index types](https://www.postgresql.org/docs/17/indexes-types.html) and [multicolumn indexes](https://www.postgresql.org/docs/17/indexes-multicolumn.html).

## Plan inspection

A local PostgreSQL 17.12 test used 50 rooms, 100 nodes, 180 messages per node and four channels per message. After `ANALYZE`, two bounded latest-20 queries on 72,000 synthetic rows used the respective single-week room and device indexes. The message digest lookup used `pk_ingested_messages` on 18,000 envelopes. The observed shared buffer hits were 16, 23 and 3 respectively. This was a warm, short sample on Docker. It establishes plan selection only. Run `EXPLAIN (ANALYZE, BUFFERS)` on populated isolated data when changing key order, workload or data distribution. ANALYZE executes the statement.

Each full envelope adds three registry index entries and twelve raw entries for four samples, before projection updates. The raw identity sequence allocates numbers without a fourth raw index. Wide message IDs increase costs at both levels. Keep IDs bounded in the wire contract. See [storage sizing](partitioning-and-retention.md#sizing).

## Logical index catalog

One row per parent or ordinary index. PostgreSQL generates physical copies with local names on each weekly partition. `ASC` is implicit. Unique entries also check for collisions. Each stored entry contains a tuple reference and page overhead, adds WAL and needs vacuum work on replacement. The cost column describes marginal storage and write activity. HOT refers to heap-only tuple updates when indexed values stay unchanged and the heap page has room.

### identity

| Table | Index | Method and ordered keys | Query and benefit | Cost |
|---|---|---|---|---|
| `identity.users` | `pk_users` | `Unique B-tree (id)` | Find account by session owner | One key per row, maintained on key changes |
| `identity.users` | `uq_users_email` | `Unique B-tree (lower(email))` | Enforce case-insensitive sign-in identity | One normalized text key and lower() per email write |
| `identity.roles` | `pk_roles` | `Unique B-tree (id)` | Resolve a membership to a role | One key per row, maintained on key changes |
| `identity.roles` | `uq_roles_name` | `Unique B-tree (name)` | Resolve stable role keys without ambiguity | One variable-length key per row, rewritten on rename |
| `identity.user_roles` | `pk_user_roles` | `Unique B-tree (user_id, role_id)` | List a user’s grants and prevent duplicate membership | One composite entry per row, maintained on key changes |
| `identity.user_roles` | `idx_user_roles_role_id_user_id` | `B-tree (role_id, user_id)` | List members starting from role | One composite entry per row, maintained on key changes |
| `identity.sessions` | `pk_sessions` | `Unique B-tree (id)` | Revoke one session by internal ID | One key per row, maintained on key changes |
| `identity.sessions` | `idx_sessions_expires_at` | `B-tree (expires_at)` | Bound cleanup batches by expiry | One timestamp per issue plus cleanup writes |
| `identity.sessions` | `idx_sessions_user_id` | `B-tree (user_id)` | List or revoke all sessions of a user | One key per row, maintained on key changes |
| `identity.sessions` | `uq_sessions_token_hash` | `Unique B-tree (token_hash)` | Resolve a presented digest to at most one session | One digest entry per issue, removed on cleanup |
| `identity.password_reset_tokens` | `pk_password_reset_tokens` | `Unique B-tree (id)` | Address one recovery request | One key per row, maintained on key changes |
| `identity.password_reset_tokens` | `idx_password_reset_outstanding_owner` | Partial B-tree on owner where used_at is null | Invalidate outstanding links | One UUID per unclaimed link |
| `identity.password_reset_tokens` | `idx_password_reset_tokens_expires_at` | `B-tree (expires_at)` | Locate expired reset requests for cleanup | One timestamp per issue plus cleanup writes |
| `identity.password_reset_tokens` | `uq_password_reset_tokens_token_hash` | `Unique B-tree (token_hash)` | Claim one unambiguous recovery token | One digest entry per issue, removed on cleanup |

### rooms

| Table | Index | Method and ordered keys | Query and benefit | Cost |
|---|---|---|---|---|
| `rooms.buildings` | `pk_buildings` | `Unique B-tree (id)` | Resolve parent of a room | One key per row, maintained on key changes |
| `rooms.buildings` | `uq_buildings_code` | `Unique B-tree (code)` | Find a building by directory code | One variable-length key per row, rewritten on rename |
| `rooms.rooms` | `pk_rooms` | `Unique B-tree (id)` | Resolve historical room regardless of archival | One key per row, maintained on key changes |
| `rooms.rooms` | `uq_rooms_building_id_code` | `Unique B-tree (building_id, code)` | List rooms in building and prevent duplicate local codes | One variable-length key per row, rewritten on rename |
| `rooms.facilities` | `pk_facilities` | `Unique B-tree (id)` | Resolve feature details from inventory | One key per row, maintained on key changes |
| `rooms.facilities` | `uq_facilities_code` | `Unique B-tree (code)` | Import assets by stable external code | One variable-length key per row, rewritten on rename |
| `rooms.room_facilities` | `pk_room_facilities` | `Unique B-tree (room_id, facility_id)` | List inventory by room without duplicate items | One composite entry per row, maintained on key changes |
| `rooms.room_facilities` | `idx_room_facilities_facility_id_room_id` | `B-tree (facility_id, room_id)` | Find rooms with a given asset before checking quantity | One composite entry per row, maintained on key changes |

### devices

| Table | Index | Method and ordered keys | Query and benefit | Cost |
|---|---|---|---|---|
| `devices.devices` | `pk_devices` | `Unique B-tree (id)` | Join credentials to a node | One key per row, maintained on key changes |
| `devices.devices` | `uq_devices_serial_number` | `Unique B-tree (serial_number)` | Identify a unique registered device at intake | One variable-length key per row, rewritten on rename |
| `devices.device_credentials` | `pk_device_credentials` | `Unique B-tree (id)` | Revoke one credential revision | One key per row, maintained on key changes |
| `devices.device_credentials` | `idx_device_credentials_device_id` | `B-tree (device_id)` | List and rotate credentials per node | One key per row, maintained on key changes |
| `devices.device_credentials` | `uq_device_credentials_credential_hash` | `Unique B-tree (credential_hash)` | Resolve digest and block shared credentials | One digest entry per issue, removed on cleanup |
| `devices.device_assignments` | `pk_device_assignments` | `Unique B-tree (id)` | Lock the particular deployment on ingestion | One key per row, maintained on key changes |
| `devices.device_assignments` | `excl_device_assignments_overlap` | `GiST (device_id, tstzrange(assigned_from, assigned_until, '[)'))` | Prevent concurrent placements and probe deployments at time t | Range and UUID, overlap checks and GiST page splits on moves |
| `devices.device_assignments` | `idx_device_assignments_room_id` | `B-tree (room_id)` | Find room deployment history across devices | One key per row, maintained on key changes |
| `devices.device_activity` | `pk_device_activity` | `Unique B-tree (device_id)` | Upsert the single activity row per node | One UUID per device, non-HOT updates add churn |

### telemetry

| Table | Index | Method and ordered keys | Query and benefit | Cost |
|---|---|---|---|---|
| `telemetry.measurement_types` | `pk_measurement_types` | `Unique B-tree (id)` | Validate channel references and retrieve bounds | One key per row, maintained on key changes |
| `telemetry.measurement_types` | `uq_measurement_types_code` | `Unique B-tree (code)` | Resolve a unique wire field to a compact ID | One variable-length key per row, rewritten on rename |
| `telemetry.ingested_messages` | `pk_ingested_messages` | `Unique B-tree (device_id, message_id)` | Arbitrate retries and retrieve original digest | Per message, UUID and variable text, uniqueness probe, retained indefinitely |
| `telemetry.ingested_messages` | `idx_ingested_messages_received_at` | `B-tree (received_at)` | Audit arrivals over time independent of device clock | Per message, narrow time entry, right-edge writes, retained indefinitely |
| `telemetry.ingested_messages` | `uq_ingested_messages_origin` | `Unique B-tree (device_id, measured_at, room_id, message_id, received_at)` | Enforce full provenance via two FKs and seek by device/time on closure | Per message, second wide unique entry with two UUIDs, text and two times, retained indefinitely |
| `telemetry.measurements` | `pk_measurements` | `Unique B-tree (device_id, message_id, measurement_type_id, measured_at)` | Reject duplicate channels and find a message within a week | Per sample, wide text-bearing unique entry, random insert locations within week |
| `telemetry.measurements` | `idx_measurements_device_id_measurement_type_id_measured_at` | `B-tree (device_id, measurement_type_id, measured_at DESC)` | Latest N or time slice for a node and channel, avoiding sort | Per sample, UUID, channel and time, active page per node and channel |
| `telemetry.measurements` | `idx_measurements_room_id_measurement_type_id_measured_at` | `B-tree (room_id, measurement_type_id, measured_at DESC)` | Latest N or time slice across a room’s devices, avoiding sort | Per sample, UUID, channel and time, active page per room and channel |
| `telemetry.latest_measurements` | `pk_latest_measurements` | `Unique B-tree (device_id, measurement_type_id)` | Arbitrate concurrent channel upserts | One narrow key per device/channel, conflict probe per candidate, churn on non-HOT updates |
| `telemetry.latest_measurements` | `idx_latest_measurements_room_id_measurement_type_id` | `B-tree (room_id, measurement_type_id)` | Fetch one room’s projected channels without touching raw history | One UUID/channel per current row, rewrites on moves or non-HOT updates |
| `telemetry.measurement_hourly` | `pk_measurement_hourly` | `Unique B-tree (room_id, measurement_type_id, bucket_start)` | Bounded per-room hourly rollups and bucket replacement | One UUID/channel/time per occupied hour, churn on recomputation |
| `telemetry.measurement_daily` | `pk_measurement_daily` | `Unique B-tree (room_id, measurement_type_id, bucket_start)` | Bounded per-room daily history and bucket replacement | One UUID/channel/time per occupied day, churn on recomputation |

### preferences

| Table | Index | Method and ordered keys | Query and benefit | Cost |
|---|---|---|---|---|
| `preferences.profiles` | `pk_profiles` | `Unique B-tree (id)` | Address one named profile for selection | One key per row, maintained on key changes |
| `preferences.profiles` | `uq_profiles_id_user_id` | `Unique B-tree (id, user_id)` | Provide exact composite target to prevent foreign ownership of revisions | One composite entry per row, maintained on key changes |
| `preferences.profiles` | `uq_profiles_user_id_active` | `Unique B-tree (user_id) WHERE is_active` | Enforce and find sole active profile | One key per matching row, updated on membership changes |
| `preferences.profiles` | `uq_profiles_user_id_default` | `Unique B-tree (user_id) WHERE is_default` | Enforce and find sole default profile | One key per matching row, updated on membership changes |
| `preferences.profiles` | `uq_profiles_user_id_name` | `Unique B-tree (user_id, lower(name)) WHERE (archived_at IS NULL)` | Prevent duplicate live names per owner and list live profiles | One normalized text and UUID entry per live profile, removed on archive |
| `preferences.profile_versions` | `pk_profile_versions` | `Unique B-tree (id)` | Lock a draft and load a revision | One key per row, maintained on key changes |
| `preferences.profile_versions` | `uq_profile_versions_id_user_id` | `Unique B-tree (id, user_id)` | Provide exact composite target to prevent cross-user runs | One composite entry per row, maintained on key changes |
| `preferences.profile_versions` | `uq_profile_versions_profile_id_version` | `Unique B-tree (profile_id, version)` | Prevent revision collisions and find newest version | One composite entry per row, maintained on key changes |
| `preferences.environmental_targets` | `pk_environmental_targets` | `Unique B-tree (profile_version_id, measurement_type_id)` | Read one range per version and channel | One composite entry per row, maintained on key changes |
| `preferences.required_facilities` | `pk_required_facilities` | `Unique B-tree (profile_version_id, facility_id)` | Load one priority per asset and version | One composite entry per row, maintained on key changes |
| `preferences.location_preferences` | `pk_location_preferences` | `Unique B-tree (id)` | Edit a single preferred location | One key per row, maintained on key changes |
| `preferences.location_preferences` | `idx_location_preferences_profile_version_id` | `B-tree (profile_version_id)` | Read all preferred locations for one version | One key per row, maintained on key changes |
| `preferences.schedule_preferences` | `pk_schedule_preferences` | `Unique B-tree (profile_version_id)` | Retrieve the sole schedule of a version | One key per row, maintained on key changes |
| `preferences.ahp_criteria` | `pk_ahp_criteria` | `Unique B-tree (profile_version_id, measurement_type_id)` | Identify channels in a specific matrix | One composite entry per row, maintained on key changes |
| `preferences.ahp_comparisons` | `pk_ahp_comparisons` | `Unique B-tree (profile_version_id, first_criterion_id, second_criterion_id)` | Read the upper triangle and prevent duplicate pairs | One composite entry per row, maintained on key changes |

### decision

| Table | Index | Method and ordered keys | Query and benefit | Cost |
|---|---|---|---|---|
| `decision.comfort_profiles` | `pk_comfort_profiles` | `Unique B-tree (id)` | Resolve policy family | One key per row, maintained on key changes |
| `decision.comfort_profiles` | `uq_comfort_profiles_name` | `Unique B-tree (name)` | Find unambiguous policy family by name | One variable-length key per row, rewritten on rename |
| `decision.comfort_profile_versions` | `pk_comfort_profile_versions` | `Unique B-tree (id)` | Find exact published policy | One key per row, maintained on key changes |
| `decision.comfort_profile_versions` | `uq_comfort_profile_versions_comfort_profile_id_version` | `Unique B-tree (comfort_profile_id, version)` | Prevent conflicting policy numbers and load latest revision | One composite entry per row, maintained on key changes |
| `decision.comfort_profile_criteria` | `pk_comfort_profile_criteria` | `Unique B-tree (comfort_profile_version_id, measurement_type_id)` | Read one compliance curve per version and channel | One composite entry per row, maintained on key changes |
| `decision.safety_rule_versions` | `pk_safety_rule_versions` | `Unique B-tree (id)` | Load mandatory policy by immutable ID | One key per row, maintained on key changes |
| `decision.safety_rule_versions` | `uq_safety_rule_versions_version` | `Unique B-tree (version)` | Retrieve a particular mandatory revision by number | One key per row, maintained on key changes |
| `decision.recommendation_runs` | `pk_recommendation_runs` | `Unique B-tree (id)` | Open a specific evaluation | One key per row, maintained on key changes |
| `decision.recommendation_runs` | `idx_recommendation_runs_user_id_evaluated_at` | `B-tree (user_id, evaluated_at DESC)` | Page through a user’s recent results in order | One composite entry per row, maintained on key changes |
| `decision.recommendation_room_scores` | `pk_recommendation_room_scores` | `Unique B-tree (run_id, room_id)` | Load all candidates or one room’s result | One composite entry per row, maintained on key changes |
| `decision.recommendation_room_scores` | `uq_recommendation_room_scores_run_id_rank` | `Unique B-tree (run_id, rank) WHERE eligible` | Fetch ordered eligible results and reject rank collisions | One key per matching row, updated on membership changes |
| `decision.recommendation_criterion_results` | `pk_recommendation_criterion_results` | `Unique B-tree (run_id, room_id, measurement_type_id)` | Fetch the criterion breakdown for a candidate | One composite entry per row, maintained on key changes |
| `decision.recommendation_input_snapshots` | `pk_recommendation_input_snapshots` | `Unique B-tree (run_id)` | Retrieve sole evidence package per evaluation | One key per row, maintained on key changes |

### alerts

| Table | Index | Method and ordered keys | Query and benefit | Cost |
|---|---|---|---|---|
| `alerts.rules` | `pk_rules` | `Unique B-tree (id)` | Resolve incident family | One key per row, maintained on key changes |
| `alerts.rule_versions` | `pk_rule_versions` | `Unique B-tree (rule_id, version)` | Look up the triggering revision or newest rule version by backward scan | One composite entry per row, maintained on key changes |
| `alerts.alerts` | `pk_alerts` | `Unique B-tree (id)` | Resolve a particular incident | One key per row, maintained on key changes |
| `alerts.alerts` | `uq_alerts_room_id_rule_id` | `Unique B-tree (room_id, rule_id) WHERE (resolved_at IS NULL)` | List open room incidents and block duplicates across rule revisions | One key per matching row, updated on membership changes |
| `alerts.acknowledgements` | `pk_acknowledgements` | `Unique B-tree (alert_id, user_id)` | List acknowledgers and prevent a user acknowledging twice | One composite entry per row, maintained on key changes |

### availability

| Table | Index | Method and ordered keys | Query and benefit | Cost |
|---|---|---|---|---|
| `availability.calendar_sources` | `pk_calendar_sources` | `Unique B-tree (id)` | Find the provider connection | One key per row, maintained on key changes |
| `availability.calendar_sources` | `uq_calendar_sources_provider_external_source_id` | `Unique B-tree (provider, external_source_id)` | Identify a tenant within its provider | One variable-length key per row, rewritten on rename |
| `availability.room_calendars` | `pk_room_calendars` | `Unique B-tree (id)` | Address an imported calendar | One key per row, maintained on key changes |
| `availability.room_calendars` | `idx_room_calendars_room_id` | `B-tree (room_id)` | Collect all calendars for a candidate room | One key per row, maintained on key changes |
| `availability.room_calendars` | `uq_room_calendars_source_id_external_calendar_id` | `Unique B-tree (source_id, external_calendar_id)` | Map the provider’s scoped calendar key on import | One variable-length key per row, rewritten on rename |
| `availability.calendar_events` | `pk_calendar_events` | `Unique B-tree (id)` | Update one local reservation | One key per row, maintained on key changes |
| `availability.calendar_events` | `idx_calendar_events_calendar_id_interval` | `GiST (calendar_id, tstzrange(starts_at, ends_at, '[)')) WHERE (status <> 'cancelled')` | Test reservation overlaps within a calendar, skipping cancellations | Range and UUID, GiST maintenance on rescheduling or cancellation |
| `availability.calendar_events` | `uq_calendar_events_calendar_id_external_event_id` | `Unique B-tree (calendar_id, external_event_id)` | Upsert provider occurrences within calendar scope | One variable-length key per row, rewritten on rename |
| `availability.sync_state` | `pk_sync_state` | `Unique B-tree (calendar_id)` | Upsert one checkpoint per calendar | One key per row, maintained on key changes |
