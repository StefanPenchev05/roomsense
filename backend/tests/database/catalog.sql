SELECT pg_temp.verify(to_regclass(name) IS NOT NULL, name)
FROM unnest(ARRAY[
    'identity.users','identity.roles','identity.user_roles','identity.sessions','identity.password_reset_tokens',
    'rooms.buildings','rooms.rooms','rooms.facilities','rooms.room_facilities',
    'devices.devices','devices.device_credentials','devices.device_assignments','devices.device_activity',
    'telemetry.measurement_types','telemetry.ingested_messages','telemetry.measurements',
    'telemetry.latest_measurements','telemetry.measurement_hourly','telemetry.measurement_daily',
    'preferences.profiles','preferences.profile_versions','preferences.environmental_targets',
    'preferences.required_facilities','preferences.location_preferences','preferences.schedule_preferences',
    'preferences.ahp_criteria','preferences.ahp_comparisons','decision.comfort_profiles',
    'decision.comfort_profile_versions','decision.comfort_profile_criteria','decision.safety_rule_versions',
    'decision.recommendation_runs','decision.recommendation_room_scores',
    'decision.recommendation_criterion_results','decision.recommendation_input_snapshots',
    'alerts.rules','alerts.rule_versions','alerts.alerts','alerts.acknowledgements',
    'availability.calendar_sources','availability.room_calendars','availability.calendar_events','availability.sync_state'
]) AS tables(name);

SELECT pg_temp.verify(EXISTS (
    SELECT FROM pg_indexes WHERE schemaname = 'telemetry' AND tablename = expected.tbl
        AND right(indexdef, length(expected.keys)) = expected.keys
), tbl || keys)
FROM (VALUES
    ('measurements', '(room_id, measurement_type_id, measured_at DESC)'),
    ('measurements', '(device_id, measurement_type_id, measured_at DESC)'),
    ('ingested_messages', '(device_id, message_id)'),
    ('ingested_messages', '(received_at)'),
    ('latest_measurements', '(device_id, measurement_type_id)'),
    ('latest_measurements', '(room_id, measurement_type_id)'),
    ('measurement_hourly', '(room_id, measurement_type_id, bucket_start)'),
    ('measurement_daily', '(room_id, measurement_type_id, bucket_start)')
) AS expected(tbl, keys);

SELECT pg_temp.verify(EXISTS (SELECT FROM pg_constraint WHERE conname = name AND convalidated), name)
FROM unnest(ARRAY['fk_measurements_message','fk_latest_measurements_message','excl_device_assignments_overlap',
    'fk_recommendation_runs_profile_owner','chk_ahp_comparisons_scale','chk_calendar_events_interval']) AS checks(name);
SELECT pg_temp.verify((SELECT count(*) = 6 FROM pg_inherits
    WHERE inhparent = 'telemetry.measurements'::regclass), 'initial partition count');

SELECT pg_temp.verify(EXISTS (
    SELECT FROM pg_indexes WHERE schemaname='identity' AND tablename='password_reset_tokens'
    AND indexname='idx_password_reset_outstanding_owner' AND indexdef LIKE '%(user_id) WHERE (used_at IS NULL)'
), 'outstanding reset index missing');
