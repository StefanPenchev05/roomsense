-- Ordered columns use pg_type names. A trailing ? marks a nullable column.
-- Match the declared tables only, leaving unrelated tables and detached weeks alone.
WITH required(table_name, columns) AS (VALUES
    ('alerts.acknowledgements', 'alert_id:uuid user_id:uuid acknowledged_at:timestamptz'),
    ('alerts.alerts', 'id:uuid rule_id:uuid rule_version:int4 room_id:uuid created_at:timestamptz resolved_at:timestamptz? resolution_reason:text?'),
    ('alerts.rule_versions', 'rule_id:uuid version:int4 room_id:uuid? measurement_type_id:int2 severity:text operator:text threshold:float8 duration_seconds:int4 created_at:timestamptz'),
    ('alerts.rules', 'id:uuid name:text enabled:bool'),
    ('availability.calendar_events', 'id:uuid calendar_id:uuid external_event_id:text starts_at:timestamptz ends_at:timestamptz status:text external_updated_at:timestamptz? synced_at:timestamptz'),
    ('availability.calendar_sources', 'id:uuid provider:text external_source_id:text'),
    ('availability.room_calendars', 'id:uuid source_id:uuid room_id:uuid external_calendar_id:text'),
    ('availability.sync_state', 'calendar_id:uuid cursor_token:text? last_attempt_at:timestamptz last_success_at:timestamptz? last_error:text? failure_count:int4 coverage_start:timestamptz? coverage_end:timestamptz?'),
    ('decision.comfort_profile_criteria', 'comfort_profile_version_id:uuid measurement_type_id:int2 curve:jsonb'),
    ('decision.comfort_profile_versions', 'id:uuid comfort_profile_id:uuid version:int4 published_at:timestamptz?'),
    ('decision.comfort_profiles', 'id:uuid name:text'),
    ('decision.recommendation_criterion_results', 'run_id:uuid room_id:uuid measurement_type_id:int2 weight:float8 compliance:float8 contribution:float8'),
    ('decision.recommendation_input_snapshots', 'run_id:uuid schema_version:int4 inputs:jsonb'),
    ('decision.recommendation_room_scores', 'run_id:uuid room_id:uuid eligible:bool exclusion_reasons:_text rank:int4? score:float8?'),
    ('decision.recommendation_runs', 'id:uuid user_id:uuid profile_version_id:uuid comfort_profile_version_id:uuid safety_rule_version_id:uuid algorithm_version:text evaluated_at:timestamptz status:text duration_ms:int4 consistency_ratio:float8?'),
    ('decision.safety_rule_versions', 'id:uuid version:int4 rules:jsonb published_at:timestamptz'),
    ('devices.device_activity', 'device_id:uuid last_seen_at:timestamptz last_measurement_at:timestamptz?'),
    ('devices.device_assignments', 'id:uuid device_id:uuid room_id:uuid assigned_from:timestamptz assigned_until:timestamptz?'),
    ('devices.device_credentials', 'id:uuid device_id:uuid credential_hash:bytea created_at:timestamptz expires_at:timestamptz? revoked_at:timestamptz?'),
    ('devices.devices', 'id:uuid serial_number:text name:text hardware_model:text? firmware_version:text? status:text registered_at:timestamptz deactivated_at:timestamptz?'),
    ('identity.password_reset_tokens', 'id:uuid user_id:uuid token_hash:bytea created_at:timestamptz expires_at:timestamptz used_at:timestamptz?'),
    ('identity.roles', 'id:uuid name:text description:text'),
    ('identity.sessions', 'id:uuid user_id:uuid token_hash:bytea created_at:timestamptz expires_at:timestamptz revoked_at:timestamptz? last_used_at:timestamptz?'),
    ('identity.user_roles', 'user_id:uuid role_id:uuid assigned_at:timestamptz'),
    ('identity.users', 'id:uuid email:text password_hash:text first_name:text last_name:text status:text email_verified_at:timestamptz? created_at:timestamptz updated_at:timestamptz'),
    ('preferences.ahp_comparisons', 'profile_version_id:uuid first_criterion_id:int2 second_criterion_id:int2 strength:int2 favor_second:bool'),
    ('preferences.ahp_criteria', 'profile_version_id:uuid measurement_type_id:int2'),
    ('preferences.environmental_targets', 'profile_version_id:uuid measurement_type_id:int2 minimum:float8? maximum:float8?'),
    ('preferences.location_preferences', 'id:uuid profile_version_id:uuid building_id:uuid? location_text:text?'),
    ('preferences.profile_versions', 'id:uuid profile_id:uuid user_id:uuid version:int4 description:text? student_count:int4 minimum_capacity:int4 flexibility:text created_at:timestamptz published_at:timestamptz?'),
    ('preferences.profiles', 'id:uuid user_id:uuid name:text is_active:bool is_default:bool archived_at:timestamptz? created_at:timestamptz'),
    ('preferences.required_facilities', 'profile_version_id:uuid facility_id:uuid quantity:int4 importance:text'),
    ('preferences.schedule_preferences', 'profile_version_id:uuid starts_at:timestamptz? duration_minutes:int4 setup_minutes:int4 require_availability:bool'),
    ('rooms.buildings', 'id:uuid name:text code:text address:text?'),
    ('rooms.facilities', 'id:uuid code:text name:text category:text'),
    ('rooms.room_facilities', 'room_id:uuid facility_id:uuid quantity:int4 source:text synced_at:timestamptz?'),
    ('rooms.rooms', 'id:uuid building_id:uuid code:text name:text floor:text? capacity:int4? room_type:text? description:text? archived_at:timestamptz? created_at:timestamptz updated_at:timestamptz'),
    ('telemetry.ingested_messages', 'device_id:uuid message_id:text assignment_id:uuid room_id:uuid schema_version:int4 payload_hash:bytea measured_at:timestamptz time_source:text received_at:timestamptz persisted_at:timestamptz'),
    ('telemetry.latest_measurements', 'device_id:uuid measurement_type_id:int2 room_id:uuid message_id:text value:float8? quality:text measured_at:timestamptz received_at:timestamptz'),
    ('telemetry.measurement_daily', 'room_id:uuid measurement_type_id:int2 bucket_start:timestamptz sample_count:int4 missing_count:int4 invalid_count:int4 minimum:float8? maximum:float8? value_sum:float8?'),
    ('telemetry.measurement_hourly', 'room_id:uuid measurement_type_id:int2 bucket_start:timestamptz sample_count:int4 missing_count:int4 invalid_count:int4 minimum:float8? maximum:float8? value_sum:float8?'),
    ('telemetry.measurement_types', 'id:int2 code:text name:text unit:text valid_min:float8? valid_max:float8?'),
    ('telemetry.measurements', 'id:int8 measured_at:timestamptz device_id:uuid room_id:uuid message_id:text measurement_type_id:int2 value:float8? quality:text received_at:timestamptz')
), week AS (
    SELECT date_trunc('week', now(), 'UTC') AS monday
)
SELECT current_setting('server_version_num')::integer / 10000 = 17
    AND current_setting('transaction_read_only') = 'off'
    AND NOT EXISTS (
        SELECT FROM required r
        LEFT JOIN pg_class c ON c.oid = to_regclass(r.table_name) AND c.relkind IN ('r', 'p')
        LEFT JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
        LEFT JOIN pg_type t ON t.oid = a.atttypid
        GROUP BY r.table_name, r.columns
        HAVING r.columns IS DISTINCT FROM string_agg(
            a.attname || ':' || t.typname || CASE WHEN a.attnotnull THEN '' ELSE '?' END,
            ' ' ORDER BY a.attnum
        )
    )
    AND EXISTS (
        SELECT FROM week
        CROSS JOIN pg_inherits i
        JOIN pg_class c ON c.oid = i.inhrelid
        WHERE i.inhparent = to_regclass('telemetry.measurements') AND NOT i.inhdetachpending
          AND c.oid = to_regclass('telemetry.measurements_' ||
              to_char(monday AT TIME ZONE 'UTC', 'YYYYMMDD'))
          AND pg_get_expr(c.relpartbound, c.oid) =
              format('FOR VALUES FROM (%L) TO (%L)', monday, monday + interval '168 hours')
    );
