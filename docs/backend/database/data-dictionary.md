# Data dictionary

The [migrations](../../../backend/migrations) define the schema. Each table lists all columns in storage order. A dash means no explicit default. An omitted nullable field then becomes SQL NULL. Transaction time (`now()`) and wall time (`clock_timestamp()`) differ. Writers maintain `updated_at`.

PK, FK and UQ mark membership in a primary key, foreign key or unique constraint. Shared labels denote a composite constraint. C labels identify checks and X marks an exclusion. Below each table the labels give the exact rules, grouped by constraint. A nullable CHECK also accepts unknown. The [index catalog](indexing-strategy.md) lists expression and partial indexes. See [integrity](integrity-and-security.md) for cross-row triggers and publication locks.

[identity](#identity) · [rooms](#rooms) · [devices](#devices) · [telemetry](#telemetry) · [preferences](#preferences) · [decision](#decision) · [alerts](#alerts) · [availability](#availability)

## identity

### `identity.users`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account key |
| `email` | `text` | No | — | C1 | Login address, unique under lower(email) |
| `password_hash` | `text` | No | — | C2 | Encoded password verifier |
| `first_name` | `text` | No | — | C3 | Given name |
| `last_name` | `text` | No | — | C3 | Family name |
| `status` | `text` | No | `'pending'` | C4 | Account lifecycle |
| `email_verified_at` | `timestamptz` | Yes | — | — | Verification instant |
| `created_at` | `timestamptz` | No | `now()` | C5 | Registration |
| `updated_at` | `timestamptz` | No | `now()` | C5 | Last account change |

- **PK** `PRIMARY KEY (id)`
- **C1** `email <> '' AND email !~ '[[:space:]]'`
- **C2** `btrim(password_hash) <> ''`
- **C3** `btrim(first_name) <> '' AND btrim(last_name) <> ''`
- **C4** `status IN ('pending', 'active', 'disabled')`
- **C5** `updated_at >= created_at`

### `identity.roles`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Role key |
| `name` | `text` | No | — | UQ1, C1 | Desktop AppRole key |
| `description` | `text` | No | — | — | Access summary |

- **PK** `PRIMARY KEY (id)`
- **UQ1** `UNIQUE (name)`
- **C1** `btrim(name) <> ''`

### `identity.user_roles`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `user_id` | `uuid` | No | — | PK, FK1 | Member account |
| `role_id` | `uuid` | No | — | PK, FK2 | Granted role |
| `assigned_at` | `timestamptz` | No | `now()` | — | Grant instant |

- **PK** `PRIMARY KEY (user_id, role_id)`
- **FK1** `FOREIGN KEY (user_id) REFERENCES identity.users(id) ON DELETE CASCADE`
- **FK2** `FOREIGN KEY (role_id) REFERENCES identity.roles(id) ON DELETE RESTRICT`

### `identity.sessions`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Session key |
| `user_id` | `uuid` | No | — | FK1 | Session owner |
| `token_hash` | `bytea` | No | — | UQ1, C1 | Unique bearer digest |
| `created_at` | `timestamptz` | No | `now()` | C2, C3, C4 | Issue time |
| `expires_at` | `timestamptz` | No | — | C2, C4 | Exclusive validity limit |
| `revoked_at` | `timestamptz` | Yes | — | C3 | Early invalidation |
| `last_used_at` | `timestamptz` | Yes | — | C4 | Latest successful use |

- **PK** `PRIMARY KEY (id)`
- **FK1** `FOREIGN KEY (user_id) REFERENCES identity.users(id) ON DELETE CASCADE`
- **UQ1** `UNIQUE (token_hash)`
- **C1** `octet_length(token_hash) > 0`
- **C2** `isfinite(expires_at) AND expires_at > created_at`
- **C3** `revoked_at >= created_at`
- **C4** `last_used_at >= created_at AND last_used_at < expires_at`

### `identity.password_reset_tokens`

Migration 0014 adds the partial index `idx_password_reset_outstanding_owner` on `user_id` for rows where `used_at IS NULL`. Password changes, resets and deactivation delete outstanding links by owner. Consumed rows retain their claim time until cleanup.

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Reset request key |
| `user_id` | `uuid` | No | — | FK1 | Account to recover |
| `token_hash` | `bytea` | No | — | UQ1, C1 | Unique reset digest |
| `created_at` | `timestamptz` | No | `now()` | C2, C3 | Issue time |
| `expires_at` | `timestamptz` | No | — | C2, C3 | Exclusive validity limit |
| `used_at` | `timestamptz` | Yes | — | C3 | Successful claim time |

- **PK** `PRIMARY KEY (id)`
- **FK1** `FOREIGN KEY (user_id) REFERENCES identity.users(id) ON DELETE CASCADE`
- **UQ1** `UNIQUE (token_hash)`
- **C1** `octet_length(token_hash) > 0`
- **C2** `isfinite(expires_at) AND expires_at > created_at`
- **C3** `used_at >= created_at AND used_at < expires_at`

## rooms

### `rooms.buildings`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Building key |
| `name` | `text` | No | — | C1 | Display label |
| `code` | `text` | No | — | UQ1, C1 | Directory code |
| `address` | `text` | Yes | — | — | Street or campus address |

- **PK** `PRIMARY KEY (id)`
- **UQ1** `UNIQUE (code)`
- **C1** `btrim(name) <> '' AND btrim(code) <> ''`

### `rooms.rooms`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Historical room key |
| `building_id` | `uuid` | No | — | FK1, UQ1 | Parent building |
| `code` | `text` | No | — | UQ1, C1 | Local directory code |
| `name` | `text` | No | — | C1 | Display label |
| `floor` | `text` | Yes | — | — | Floor label including mezzanines |
| `capacity` | `integer` | Yes | — | C2 | Seats, unknown if null |
| `room_type` | `text` | Yes | — | — | Classroom classification |
| `description` | `text` | Yes | — | — | Room notes |
| `archived_at` | `timestamptz` | Yes | — | C4 | Removal from active inventory |
| `created_at` | `timestamptz` | No | `now()` | C3, C4 | Registration |
| `updated_at` | `timestamptz` | No | `now()` | C3 | Last directory edit |

- **PK** `PRIMARY KEY (id)`
- **FK1** `FOREIGN KEY (building_id) REFERENCES rooms.buildings(id) ON DELETE RESTRICT`
- **UQ1** `UNIQUE (building_id, code)`
- **C1** `btrim(code) <> '' AND btrim(name) <> ''`
- **C2** `capacity >= 0`
- **C3** `updated_at >= created_at`
- **C4** `archived_at >= created_at`

### `rooms.facilities`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Facility key |
| `code` | `text` | No | — | UQ1, C1 | Inventory identifier |
| `name` | `text` | No | — | C1 | Display label |
| `category` | `text` | No | — | C1 | Equipment, accessibility or other class |

- **PK** `PRIMARY KEY (id)`
- **UQ1** `UNIQUE (code)`
- **C1** `btrim(code) <> '' AND btrim(name) <> '' AND btrim(category) <> ''`

### `rooms.room_facilities`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `room_id` | `uuid` | No | — | PK, FK1 | Equipped room |
| `facility_id` | `uuid` | No | — | PK, FK2 | Inventory item |
| `quantity` | `integer` | No | `1` | C1 | Units present |
| `source` | `text` | No | `'manual'` | C2 | Manual entry or provider key |
| `synced_at` | `timestamptz` | Yes | — | — | Last imported observation |

- **PK** `PRIMARY KEY (room_id, facility_id)`
- **FK1** `FOREIGN KEY (room_id) REFERENCES rooms.rooms(id) ON DELETE RESTRICT`
- **FK2** `FOREIGN KEY (facility_id) REFERENCES rooms.facilities(id) ON DELETE RESTRICT`
- **C1** `quantity > 0`
- **C2** `btrim(source) <> ''`

## devices

### `devices.devices`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Registry key |
| `serial_number` | `text` | No | — | UQ1, C1 | Unique external serial |
| `name` | `text` | No | — | C1 | Display label |
| `hardware_model` | `text` | Yes | — | — | Board designation |
| `firmware_version` | `text` | Yes | — | — | Reported software revision |
| `status` | `text` | No | `'active'` | C2 | Administrative state |
| `registered_at` | `timestamptz` | No | `now()` | C2 | Enrolment time |
| `deactivated_at` | `timestamptz` | Yes | — | C2 | Start of inactivity |

- **PK** `PRIMARY KEY (id)`
- **UQ1** `UNIQUE (serial_number)`
- **C1** `btrim(serial_number) <> '' AND btrim(name) <> ''`
- **C2** `(status = 'active' AND deactivated_at IS NULL) OR (status = 'inactive' AND deactivated_at IS NOT NULL AND deactivated_at >= registered_at)`

### `devices.device_credentials`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Credential revision key |
| `device_id` | `uuid` | No | — | FK1 | Authenticated node |
| `credential_hash` | `bytea` | No | — | UQ1, C1 | Unique secret digest |
| `created_at` | `timestamptz` | No | `now()` | C2, C3 | Provisioning time |
| `expires_at` | `timestamptz` | Yes | — | C2 | Optional expiry |
| `revoked_at` | `timestamptz` | Yes | — | C3 | Early invalidation |

- **PK** `PRIMARY KEY (id)`
- **FK1** `FOREIGN KEY (device_id) REFERENCES devices.devices(id) ON DELETE RESTRICT`
- **UQ1** `UNIQUE (credential_hash)`
- **C1** `octet_length(credential_hash) > 0`
- **C2** `isfinite(expires_at) AND expires_at > created_at`
- **C3** `revoked_at >= created_at`

### `devices.device_assignments`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Deployment key |
| `device_id` | `uuid` | No | — | FK1, X | Assigned node |
| `room_id` | `uuid` | No | — | FK2 | Historical destination |
| `assigned_from` | `timestamptz` | No | — | C1 | Inclusive validity start |
| `assigned_until` | `timestamptz` | Yes | — | C1 | Exclusive end, open if null |

- **PK** `PRIMARY KEY (id)`
- **FK1** `FOREIGN KEY (device_id) REFERENCES devices.devices(id) ON DELETE RESTRICT`
- **FK2** `FOREIGN KEY (room_id) REFERENCES rooms.rooms(id) ON DELETE RESTRICT`
- **X** `EXCLUDE USING gist (device_id WITH =, tstzrange(assigned_from, assigned_until, '[)'::text) WITH &&)`
- **C1** `isfinite(assigned_from) AND (assigned_until IS NULL OR (isfinite(assigned_until) AND assigned_until > assigned_from))`

### `devices.device_activity`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `device_id` | `uuid` | No | — | PK, FK1 | Reporting node |
| `last_seen_at` | `timestamptz` | No | — | — | Latest observed contact |
| `last_measurement_at` | `timestamptz` | Yes | — | — | Latest sample time |

- **PK** `PRIMARY KEY (device_id)`
- **FK1** `FOREIGN KEY (device_id) REFERENCES devices.devices(id) ON DELETE CASCADE`

## telemetry

### `telemetry.measurement_types`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `smallint` | No | — | PK | Stable channel number |
| `code` | `text` | No | — | UQ1, C1 | Wire field |
| `name` | `text` | No | — | C1 | Metric label |
| `unit` | `text` | No | — | C1 | Canonical unit |
| `valid_min` | `double precision` | Yes | — | C2 | Inclusive physical floor if known |
| `valid_max` | `double precision` | Yes | — | C2 | Inclusive physical ceiling if known |

- **PK** `PRIMARY KEY (id)`
- **UQ1** `UNIQUE (code)`
- **C1** `btrim(code) <> '' AND btrim(name) <> '' AND btrim(unit) <> ''`
- **C2** `(valid_min IS NULL OR (valid_min > '-Infinity' AND valid_min < 'Infinity')) AND (valid_max IS NULL OR (valid_max > '-Infinity' AND valid_max < 'Infinity')) AND (valid_min IS NULL OR valid_max IS NULL OR valid_min < valid_max)`

### `telemetry.ingested_messages`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `device_id` | `uuid` | No | — | PK, UQ1 | Reporting node checked against assignment |
| `message_id` | `text` | No | — | PK, UQ1, C1 | Device-scoped retry key, C collation |
| `assignment_id` | `uuid` | No | — | FK1 | Deployment covering observation |
| `room_id` | `uuid` | No | — | UQ1 | Room checked against assignment |
| `schema_version` | `integer` | No | — | C2 | Envelope format revision |
| `payload_hash` | `bytea` | No | — | C3 | Digest of the original payload semantics |
| `measured_at` | `timestamptz` | No | — | UQ1, C4 | Effective observation instant |
| `time_source` | `text` | No | `'device'` | C4 | Origin of observation time |
| `received_at` | `timestamptz` | No | — | UQ1, C4 | Initial server reception |
| `persisted_at` | `timestamptz` | No | `clock_timestamp()` | — | Insert clock before commit |

- **PK** `PRIMARY KEY (device_id, message_id)`
- **FK1** `FOREIGN KEY (assignment_id) REFERENCES devices.device_assignments(id) ON DELETE RESTRICT`
- **UQ1** `UNIQUE (device_id, measured_at, room_id, message_id, received_at)`
- **C1** `btrim(message_id) <> ''`
- **C2** `schema_version > 0`
- **C3** `octet_length(payload_hash) > 0`
- **C4** `isfinite(measured_at) AND isfinite(received_at) AND (time_source = 'device' OR (time_source = 'server' AND measured_at = received_at))`

### `telemetry.measurements`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `bigint` | No | `GENERATED ALWAYS AS IDENTITY` | — | Generated row number, no standalone uniqueness constraint |
| `measured_at` | `timestamptz` | No | — | PK, FK1 | Observation and partition key |
| `device_id` | `uuid` | No | — | PK, FK1 | Reporting node |
| `room_id` | `uuid` | No | — | FK1 | Room at observation |
| `message_id` | `text` | No | — | PK, FK1 | Origin key, C collation |
| `measurement_type_id` | `smallint` | No | — | PK, FK2 | Sample channel |
| `value` | `double precision` | Yes | — | C1 | Finite reading or null |
| `quality` | `text` | No | — | C1 | Sample validity at ingestion |
| `received_at` | `timestamptz` | No | — | FK1 | Initial server reception |

- **PK** `PRIMARY KEY (device_id, message_id, measurement_type_id, measured_at)`
- **FK1** `FOREIGN KEY (device_id, measured_at, room_id, message_id, received_at) REFERENCES telemetry.ingested_messages(device_id, measured_at, room_id, message_id, received_at) ON DELETE RESTRICT`
- **FK2** `FOREIGN KEY (measurement_type_id) REFERENCES telemetry.measurement_types(id) ON DELETE RESTRICT`
- **C1** `(quality = 'valid' AND value IS NOT NULL AND value > '-Infinity' AND value < 'Infinity') OR (quality IN ('missing', 'invalid') AND value IS NULL)`

### `telemetry.latest_measurements`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `device_id` | `uuid` | No | — | PK, FK1 | Reporting node |
| `measurement_type_id` | `smallint` | No | — | PK, FK2 | Latest channel |
| `room_id` | `uuid` | No | — | FK1 | Room at observation |
| `message_id` | `text` | No | — | FK1 | Tie breaker, C collation |
| `value` | `double precision` | Yes | — | C1 | Projected reading or null |
| `quality` | `text` | No | — | C1 | Most recent quality |
| `measured_at` | `timestamptz` | No | — | FK1 | Ordering instant |
| `received_at` | `timestamptz` | No | — | FK1 | Initial server reception |

- **PK** `PRIMARY KEY (device_id, measurement_type_id)`
- **FK1** `FOREIGN KEY (device_id, measured_at, room_id, message_id, received_at) REFERENCES telemetry.ingested_messages(device_id, measured_at, room_id, message_id, received_at) ON DELETE RESTRICT`
- **FK2** `FOREIGN KEY (measurement_type_id) REFERENCES telemetry.measurement_types(id) ON DELETE RESTRICT`
- **C1** `(quality = 'valid' AND value IS NOT NULL AND value > '-Infinity' AND value < 'Infinity') OR (quality IN ('missing', 'invalid') AND value IS NULL)`

### `telemetry.measurement_hourly`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `room_id` | `uuid` | No | — | PK, FK1 | Historical room |
| `measurement_type_id` | `smallint` | No | — | PK, FK2 | Channel |
| `bucket_start` | `timestamptz` | No | — | PK, C1 | UTC bucket boundary |
| `sample_count` | `integer` | No | — | C2, C3 | Valid sample count |
| `missing_count` | `integer` | No | `0` | C2 | Explicit missing samples |
| `invalid_count` | `integer` | No | `0` | C2 | Rejected-quality samples recorded |
| `minimum` | `double precision` | Yes | — | C3 | Lowest valid value |
| `maximum` | `double precision` | Yes | — | C3 | Highest valid value |
| `value_sum` | `double precision` | Yes | — | C3 | Total of valid readings |

- **PK** `PRIMARY KEY (room_id, measurement_type_id, bucket_start)`
- **FK1** `FOREIGN KEY (room_id) REFERENCES rooms.rooms(id) ON DELETE RESTRICT`
- **FK2** `FOREIGN KEY (measurement_type_id) REFERENCES telemetry.measurement_types(id) ON DELETE RESTRICT`
- **C1** `isfinite(bucket_start) AND date_trunc('hour', bucket_start, 'UTC') = bucket_start`
- **C2** `sample_count >= 0 AND missing_count >= 0 AND invalid_count >= 0`
- **C3** `(sample_count = 0 AND minimum IS NULL AND maximum IS NULL AND value_sum IS NULL) OR (sample_count > 0 AND minimum IS NOT NULL AND maximum IS NOT NULL AND value_sum IS NOT NULL AND minimum > '-Infinity' AND minimum <= maximum AND maximum < 'Infinity' AND value_sum > '-Infinity' AND value_sum < 'Infinity')`

### `telemetry.measurement_daily`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `room_id` | `uuid` | No | — | PK, FK1 | Historical room |
| `measurement_type_id` | `smallint` | No | — | PK, FK2 | Channel |
| `bucket_start` | `timestamptz` | No | — | PK, C1 | UTC bucket boundary |
| `sample_count` | `integer` | No | — | C2, C3 | Valid sample count |
| `missing_count` | `integer` | No | `0` | C2 | Explicit missing samples |
| `invalid_count` | `integer` | No | `0` | C2 | Rejected-quality samples recorded |
| `minimum` | `double precision` | Yes | — | C3 | Lowest valid value |
| `maximum` | `double precision` | Yes | — | C3 | Highest valid value |
| `value_sum` | `double precision` | Yes | — | C3 | Total of valid readings |

- **PK** `PRIMARY KEY (room_id, measurement_type_id, bucket_start)`
- **FK1** `FOREIGN KEY (room_id) REFERENCES rooms.rooms(id) ON DELETE RESTRICT`
- **FK2** `FOREIGN KEY (measurement_type_id) REFERENCES telemetry.measurement_types(id) ON DELETE RESTRICT`
- **C1** `isfinite(bucket_start) AND date_trunc('day', bucket_start, 'UTC') = bucket_start`
- **C2** `sample_count >= 0 AND missing_count >= 0 AND invalid_count >= 0`
- **C3** `(sample_count = 0 AND minimum IS NULL AND maximum IS NULL AND value_sum IS NULL) OR (sample_count > 0 AND minimum IS NOT NULL AND maximum IS NOT NULL AND value_sum IS NOT NULL AND minimum > '-Infinity' AND minimum <= maximum AND maximum < 'Infinity' AND value_sum > '-Infinity' AND value_sum < 'Infinity')`

## preferences

### `preferences.profiles`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK, UQ1 | Profile key |
| `user_id` | `uuid` | No | — | FK1, UQ1 | Sole owner |
| `name` | `text` | No | — | C1 | Display name, unique ignoring case among live profiles per owner |
| `is_active` | `boolean` | No | `false` | C2 | Current selection, unique per owner when true |
| `is_default` | `boolean` | No | `false` | C2 | Startup selection, unique per owner when true |
| `archived_at` | `timestamptz` | Yes | — | C2 | Retirement time |
| `created_at` | `timestamptz` | No | `now()` | — | Creation instant |

- **PK** `PRIMARY KEY (id)`
- **FK1** `FOREIGN KEY (user_id) REFERENCES identity.users(id) ON DELETE RESTRICT`
- **UQ1** `UNIQUE (id, user_id)`
- **C1** `name = btrim(name) AND length(name) BETWEEN 1 AND 60`
- **C2** `archived_at IS NULL OR (NOT is_active AND NOT is_default)`

### `preferences.profile_versions`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK, UQ2 | Revision key |
| `profile_id` | `uuid` | No | — | FK1, UQ1 | Parent profile |
| `user_id` | `uuid` | No | — | FK1, UQ2 | Same owner as profile |
| `version` | `integer` | No | — | UQ1, C1 | Revision within profile |
| `description` | `text` | Yes | — | — | Teaching notes |
| `student_count` | `integer` | No | — | C2 | Group size |
| `minimum_capacity` | `integer` | No | — | C2 | Required seats |
| `flexibility` | `text` | No | `'balanced'` | C3 | Tolerance choice |
| `created_at` | `timestamptz` | No | `now()` | C4 | Draft creation |
| `published_at` | `timestamptz` | Yes | — | C4 | Freeze instant, null for draft |

- **PK** `PRIMARY KEY (id)`
- **FK1** `FOREIGN KEY (profile_id, user_id) REFERENCES preferences.profiles(id, user_id) ON DELETE RESTRICT`
- **UQ1** `UNIQUE (profile_id, version)`
- **UQ2** `UNIQUE (id, user_id)`
- **C1** `version > 0`
- **C2** `student_count > 0 AND minimum_capacity >= student_count`
- **C3** `flexibility IN ('close', 'balanced', 'flexible')`
- **C4** `published_at >= created_at`

### `preferences.environmental_targets`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `profile_version_id` | `uuid` | No | — | PK, FK1 | Teaching revision |
| `measurement_type_id` | `smallint` | No | — | PK, FK2 | Target channel |
| `minimum` | `double precision` | Yes | — | C1 | Optional comfort floor |
| `maximum` | `double precision` | Yes | — | C1 | Optional comfort ceiling |

- **PK** `PRIMARY KEY (profile_version_id, measurement_type_id)`
- **FK1** `FOREIGN KEY (profile_version_id) REFERENCES preferences.profile_versions(id) ON DELETE RESTRICT`
- **FK2** `FOREIGN KEY (measurement_type_id) REFERENCES telemetry.measurement_types(id) ON DELETE RESTRICT`
- **C1** `(minimum IS NOT NULL OR maximum IS NOT NULL) AND (minimum IS NULL OR (minimum > '-Infinity' AND minimum < 'Infinity')) AND (maximum IS NULL OR (maximum > '-Infinity' AND maximum < 'Infinity')) AND (minimum IS NULL OR maximum IS NULL OR minimum < maximum)`

### `preferences.required_facilities`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `profile_version_id` | `uuid` | No | — | PK, FK1 | Teaching revision |
| `facility_id` | `uuid` | No | — | PK, FK2 | Requested asset or access feature |
| `quantity` | `integer` | No | `1` | C1 | Units requested |
| `importance` | `text` | No | `'required'` | C2 | Hard requirement or preference |

- **PK** `PRIMARY KEY (profile_version_id, facility_id)`
- **FK1** `FOREIGN KEY (profile_version_id) REFERENCES preferences.profile_versions(id) ON DELETE RESTRICT`
- **FK2** `FOREIGN KEY (facility_id) REFERENCES rooms.facilities(id) ON DELETE RESTRICT`
- **C1** `quantity > 0`
- **C2** `importance IN ('required', 'preferred')`

### `preferences.location_preferences`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Location entry key |
| `profile_version_id` | `uuid` | No | — | FK1 | Teaching revision |
| `building_id` | `uuid` | Yes | — | FK2, C1 | Preferred campus building |
| `location_text` | `text` | Yes | — | C1 | Free-form location cue |

- **PK** `PRIMARY KEY (id)`
- **FK1** `FOREIGN KEY (profile_version_id) REFERENCES preferences.profile_versions(id) ON DELETE RESTRICT`
- **FK2** `FOREIGN KEY (building_id) REFERENCES rooms.buildings(id) ON DELETE RESTRICT`
- **C1** `building_id IS NOT NULL OR coalesce(btrim(location_text), '') <> ''`

### `preferences.schedule_preferences`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `profile_version_id` | `uuid` | No | — | PK, FK1 | Teaching revision |
| `starts_at` | `timestamptz` | Yes | — | C2 | Planned class instant |
| `duration_minutes` | `integer` | No | — | C1 | Teaching time |
| `setup_minutes` | `integer` | No | `0` | C2 | Lead time before class |
| `require_availability` | `boolean` | No | `true` | — | Require confirmed room availability |

- **PK** `PRIMARY KEY (profile_version_id)`
- **FK1** `FOREIGN KEY (profile_version_id) REFERENCES preferences.profile_versions(id) ON DELETE RESTRICT`
- **C1** `duration_minutes BETWEEN 1 AND 1440`
- **C2** `setup_minutes IN (0, 15, 30) AND (starts_at IS NOT NULL OR setup_minutes = 0)`

### `preferences.ahp_criteria`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `profile_version_id` | `uuid` | No | — | PK, FK1 | Teaching revision |
| `measurement_type_id` | `smallint` | No | — | PK, FK2 | Participating environmental criterion |

- **PK** `PRIMARY KEY (profile_version_id, measurement_type_id)`
- **FK1** `FOREIGN KEY (profile_version_id) REFERENCES preferences.profile_versions(id) ON DELETE RESTRICT`
- **FK2** `FOREIGN KEY (measurement_type_id) REFERENCES telemetry.measurement_types(id) ON DELETE RESTRICT`

### `preferences.ahp_comparisons`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `profile_version_id` | `uuid` | No | — | PK, FK1, FK2 | Shared teaching revision |
| `first_criterion_id` | `smallint` | No | — | PK, FK1, C1 | Lower channel number |
| `second_criterion_id` | `smallint` | No | — | PK, FK2, C1 | Higher channel number |
| `strength` | `smallint` | No | — | C2 | Exact positive intensity |
| `favor_second` | `boolean` | No | `false` | C2 | Use reciprocal for first over second |

- **PK** `PRIMARY KEY (profile_version_id, first_criterion_id, second_criterion_id)`
- **FK1** `FOREIGN KEY (profile_version_id, first_criterion_id) REFERENCES preferences.ahp_criteria(profile_version_id, measurement_type_id) ON DELETE RESTRICT`
- **FK2** `FOREIGN KEY (profile_version_id, second_criterion_id) REFERENCES preferences.ahp_criteria(profile_version_id, measurement_type_id) ON DELETE RESTRICT`
- **C1** `first_criterion_id < second_criterion_id`
- **C2** `strength IN (1, 3, 5, 7, 9) AND (strength <> 1 OR NOT favor_second)`

## decision

### `decision.comfort_profiles`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Comfort policy family key |
| `name` | `text` | No | — | UQ1, C1 | Policy name |

- **PK** `PRIMARY KEY (id)`
- **UQ1** `UNIQUE (name)`
- **C1** `btrim(name) <> ''`

### `decision.comfort_profile_versions`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Comfort revision key |
| `comfort_profile_id` | `uuid` | No | — | FK1, UQ1 | Policy family |
| `version` | `integer` | No | — | UQ1, C1 | Revision within family |
| `published_at` | `timestamptz` | Yes | — | — | Freeze instant, null for draft |

- **PK** `PRIMARY KEY (id)`
- **FK1** `FOREIGN KEY (comfort_profile_id) REFERENCES decision.comfort_profiles(id) ON DELETE RESTRICT`
- **UQ1** `UNIQUE (comfort_profile_id, version)`
- **C1** `version > 0`

### `decision.comfort_profile_criteria`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `comfort_profile_version_id` | `uuid` | No | — | PK, FK1 | Comfort revision |
| `measurement_type_id` | `smallint` | No | — | PK, FK2 | Scored channel |
| `curve` | `jsonb` | No | — | C1 | Version-specific compliance curve parameters |

- **PK** `PRIMARY KEY (comfort_profile_version_id, measurement_type_id)`
- **FK1** `FOREIGN KEY (comfort_profile_version_id) REFERENCES decision.comfort_profile_versions(id) ON DELETE RESTRICT`
- **FK2** `FOREIGN KEY (measurement_type_id) REFERENCES telemetry.measurement_types(id) ON DELETE RESTRICT`
- **C1** `jsonb_typeof(curve) = 'object' AND curve <> '{}'`

### `decision.safety_rule_versions`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Safety policy key |
| `version` | `integer` | No | — | UQ1, C1 | Global policy revision |
| `rules` | `jsonb` | No | — | C2 | Independent mandatory rules |
| `published_at` | `timestamptz` | No | `now()` | — | Publication time |

- **PK** `PRIMARY KEY (id)`
- **UQ1** `UNIQUE (version)`
- **C1** `version > 0`
- **C2** `jsonb_typeof(rules) = 'object' AND rules <> '{}'`

### `decision.recommendation_runs`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Evaluation key |
| `user_id` | `uuid` | No | — | FK1 | Requesting account, must own revision |
| `profile_version_id` | `uuid` | No | — | FK1 | Published teaching revision |
| `comfort_profile_version_id` | `uuid` | No | — | FK2 | Published comfort revision |
| `safety_rule_version_id` | `uuid` | No | — | FK3 | Mandatory policy applied |
| `algorithm_version` | `text` | No | — | C1 | Scoring implementation identifier |
| `evaluated_at` | `timestamptz` | No | — | — | As-of time for freshness and decisions |
| `status` | `text` | No | — | C2 | Terminal outcome |
| `duration_ms` | `integer` | No | — | C3 | Elapsed milliseconds |
| `consistency_ratio` | `double precision` | Yes | — | C4 | AHP consistency diagnostic |

- **PK** `PRIMARY KEY (id)`
- **FK1** `FOREIGN KEY (profile_version_id, user_id) REFERENCES preferences.profile_versions(id, user_id) ON DELETE RESTRICT`
- **FK2** `FOREIGN KEY (comfort_profile_version_id) REFERENCES decision.comfort_profile_versions(id) ON DELETE RESTRICT`
- **FK3** `FOREIGN KEY (safety_rule_version_id) REFERENCES decision.safety_rule_versions(id) ON DELETE RESTRICT`
- **C1** `btrim(algorithm_version) <> ''`
- **C2** `status IN ('completed', 'failed')`
- **C3** `duration_ms >= 0`
- **C4** `consistency_ratio >= 0 AND consistency_ratio < 'Infinity'`

### `decision.recommendation_room_scores`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `run_id` | `uuid` | No | — | PK, FK1 | Evaluation |
| `room_id` | `uuid` | No | — | PK, FK2 | Candidate room |
| `eligible` | `boolean` | No | — | C1 | Passed all filters |
| `exclusion_reasons` | `text[]` | No | `'{}'` | C1 | Exclusion codes for rejected candidates |
| `rank` | `integer` | Yes | — | C1 | Unique place among eligible rooms in run |
| `score` | `double precision` | Yes | — | C1, C2 | Normalized total for eligible room |

- **PK** `PRIMARY KEY (run_id, room_id)`
- **FK1** `FOREIGN KEY (run_id) REFERENCES decision.recommendation_runs(id) ON DELETE RESTRICT`
- **FK2** `FOREIGN KEY (room_id) REFERENCES rooms.rooms(id) ON DELETE RESTRICT`
- **C1** `(eligible AND cardinality(exclusion_reasons) = 0 AND rank IS NOT NULL AND rank > 0 AND score IS NOT NULL) OR (NOT eligible AND cardinality(exclusion_reasons) > 0 AND rank IS NULL AND score IS NULL)`
- **C2** `score BETWEEN 0 AND 1`

### `decision.recommendation_criterion_results`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `run_id` | `uuid` | No | — | PK, FK1 | Evaluation |
| `room_id` | `uuid` | No | — | PK, FK1 | Scored room |
| `measurement_type_id` | `smallint` | No | — | PK, FK2 | Evaluated criterion |
| `weight` | `double precision` | No | — | C1 | Relative importance |
| `compliance` | `double precision` | No | — | C2 | Normalized satisfaction |
| `contribution` | `double precision` | No | — | C3 | Weighted term |

- **PK** `PRIMARY KEY (run_id, room_id, measurement_type_id)`
- **FK1** `FOREIGN KEY (run_id, room_id) REFERENCES decision.recommendation_room_scores(run_id, room_id) ON DELETE RESTRICT`
- **FK2** `FOREIGN KEY (measurement_type_id) REFERENCES telemetry.measurement_types(id) ON DELETE RESTRICT`
- **C1** `weight BETWEEN 0 AND 1`
- **C2** `compliance BETWEEN 0 AND 1`
- **C3** `contribution BETWEEN 0 AND 1`

### `decision.recommendation_input_snapshots`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `run_id` | `uuid` | No | — | PK, FK1 | Evaluation |
| `schema_version` | `integer` | No | — | C1 | Snapshot format revision |
| `inputs` | `jsonb` | No | — | C2 | Self-contained evaluation evidence |

- **PK** `PRIMARY KEY (run_id)`
- **FK1** `FOREIGN KEY (run_id) REFERENCES decision.recommendation_runs(id) ON DELETE RESTRICT`
- **C1** `schema_version > 0`
- **C2** `jsonb_typeof(inputs) = 'object' AND inputs ?& ARRAY['rooms', 'measurements', 'availability'] AND jsonb_typeof(inputs->'rooms') = 'array' AND jsonb_typeof(inputs->'measurements') = 'array' AND jsonb_typeof(inputs->'availability') = 'array'`

## alerts

### `alerts.rules`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Rule family key |
| `name` | `text` | No | — | C1 | Operator-facing label |
| `enabled` | `boolean` | No | `true` | — | Administrative switch |

- **PK** `PRIMARY KEY (id)`
- **C1** `btrim(name) <> ''`

### `alerts.rule_versions`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `rule_id` | `uuid` | No | — | PK, FK1 | Rule family |
| `version` | `integer` | No | — | PK, C1 | Revision within family |
| `room_id` | `uuid` | Yes | — | FK2 | Specific room or global if null |
| `measurement_type_id` | `smallint` | No | — | FK3 | Monitored channel |
| `severity` | `text` | No | — | C2 | Notification level |
| `operator` | `text` | No | — | C3 | Threshold comparator |
| `threshold` | `double precision` | No | — | C4 | Configured limit in channel units |
| `duration_seconds` | `integer` | No | `0` | C5 | Required persistence before opening |
| `created_at` | `timestamptz` | No | `now()` | — | Revision time |

- **PK** `PRIMARY KEY (rule_id, version)`
- **FK1** `FOREIGN KEY (rule_id) REFERENCES alerts.rules(id) ON DELETE RESTRICT`
- **FK2** `FOREIGN KEY (room_id) REFERENCES rooms.rooms(id) ON DELETE RESTRICT`
- **FK3** `FOREIGN KEY (measurement_type_id) REFERENCES telemetry.measurement_types(id) ON DELETE RESTRICT`
- **C1** `version > 0`
- **C2** `severity IN ('info', 'warning', 'critical')`
- **C3** `operator IN ('<', '<=', '>', '>=')`
- **C4** `threshold > '-Infinity' AND threshold < 'Infinity'`
- **C5** `duration_seconds >= 0`

### `alerts.alerts`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Incident key |
| `rule_id` | `uuid` | No | — | FK1 | Rule family, one open incident per room and family |
| `rule_version` | `integer` | No | — | FK1 | Triggering revision |
| `room_id` | `uuid` | No | — | FK2 | Affected room |
| `created_at` | `timestamptz` | No | `now()` | C1 | Opening instant |
| `resolved_at` | `timestamptz` | Yes | — | C1 | Closure instant |
| `resolution_reason` | `text` | Yes | — | C1 | Closure explanation |

- **PK** `PRIMARY KEY (id)`
- **FK1** `FOREIGN KEY (rule_id, rule_version) REFERENCES alerts.rule_versions(rule_id, version) ON DELETE RESTRICT`
- **FK2** `FOREIGN KEY (room_id) REFERENCES rooms.rooms(id) ON DELETE RESTRICT`
- **C1** `(resolved_at IS NULL AND resolution_reason IS NULL) OR (resolved_at IS NOT NULL AND resolved_at >= created_at)`

### `alerts.acknowledgements`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `alert_id` | `uuid` | No | — | PK, FK1 | Incident |
| `user_id` | `uuid` | No | — | PK, FK2 | Individual acknowledging account |
| `acknowledged_at` | `timestamptz` | No | `now()` | — | Acknowledgement time |

- **PK** `PRIMARY KEY (alert_id, user_id)`
- **FK1** `FOREIGN KEY (alert_id) REFERENCES alerts.alerts(id) ON DELETE RESTRICT`
- **FK2** `FOREIGN KEY (user_id) REFERENCES identity.users(id) ON DELETE RESTRICT`

## availability

### `availability.calendar_sources`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Provider connection key |
| `provider` | `text` | No | — | UQ1, C1 | Provider identifier |
| `external_source_id` | `text` | No | — | UQ1, C1 | Tenant or account within provider |

- **PK** `PRIMARY KEY (id)`
- **UQ1** `UNIQUE (provider, external_source_id)`
- **C1** `btrim(provider) <> '' AND btrim(external_source_id) <> ''`

### `availability.room_calendars`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Calendar key |
| `source_id` | `uuid` | No | — | FK1, UQ1 | Provider connection |
| `room_id` | `uuid` | No | — | FK2 | Mapped room |
| `external_calendar_id` | `text` | No | — | UQ1, C1 | Provider calendar key within connection |

- **PK** `PRIMARY KEY (id)`
- **FK1** `FOREIGN KEY (source_id) REFERENCES availability.calendar_sources(id) ON DELETE RESTRICT`
- **FK2** `FOREIGN KEY (room_id) REFERENCES rooms.rooms(id) ON DELETE RESTRICT`
- **UQ1** `UNIQUE (source_id, external_calendar_id)`
- **C1** `btrim(external_calendar_id) <> ''`

### `availability.calendar_events`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Local reservation key |
| `calendar_id` | `uuid` | No | — | FK1, UQ1 | Owning calendar |
| `external_event_id` | `text` | No | — | UQ1, C1 | Occurrence key within calendar |
| `starts_at` | `timestamptz` | No | — | C2 | Inclusive reservation start |
| `ends_at` | `timestamptz` | No | — | C2 | Exclusive reservation end |
| `status` | `text` | No | — | C3 | Provider lifecycle |
| `external_updated_at` | `timestamptz` | Yes | — | — | Provider revision time |
| `synced_at` | `timestamptz` | No | `now()` | — | Last local import |

- **PK** `PRIMARY KEY (id)`
- **FK1** `FOREIGN KEY (calendar_id) REFERENCES availability.room_calendars(id) ON DELETE RESTRICT`
- **UQ1** `UNIQUE (calendar_id, external_event_id)`
- **C1** `btrim(external_event_id) <> ''`
- **C2** `isfinite(starts_at) AND isfinite(ends_at) AND starts_at < ends_at`
- **C3** `status IN ('confirmed', 'tentative', 'cancelled')`

### `availability.sync_state`

| Column | Type | Nullable | Default | Keys and checks | Purpose |
|---|---|---|---|---|---|
| `calendar_id` | `uuid` | No | — | PK, FK1 | Tracked calendar |
| `cursor_token` | `text` | Yes | — | — | Opaque incremental checkpoint |
| `last_attempt_at` | `timestamptz` | No | — | — | Most recent attempt |
| `last_success_at` | `timestamptz` | Yes | — | C2 | Most recent completed sync |
| `last_error` | `text` | Yes | — | C1 | Sanitized failure summary |
| `failure_count` | `integer` | No | `0` | C1 | Consecutive failures |
| `coverage_start` | `timestamptz` | Yes | — | C2 | Inclusive verified coverage start |
| `coverage_end` | `timestamptz` | Yes | — | C2 | Exclusive verified coverage end |

- **PK** `PRIMARY KEY (calendar_id)`
- **FK1** `FOREIGN KEY (calendar_id) REFERENCES availability.room_calendars(id) ON DELETE RESTRICT`
- **C1** `failure_count >= 0 AND (failure_count = 0) = (last_error IS NULL)`
- **C2** `(coverage_start IS NULL AND coverage_end IS NULL) OR (last_success_at IS NOT NULL AND coverage_start IS NOT NULL AND coverage_end IS NOT NULL AND coverage_start < coverage_end)`
