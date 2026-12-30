INSERT INTO telemetry.ingested_messages
    (device_id, message_id, assignment_id, room_id, schema_version, payload_hash, measured_at, received_at)
SELECT device_id, 'm1', id, room_id, 1, 'hash', '2024-01-01 00:00Z', '2024-01-01 00:01Z'
FROM devices.device_assignments;

INSERT INTO telemetry.measurements
    (device_id, room_id, message_id, measured_at, received_at, measurement_type_id, quality, value)
SELECT device_id, room_id, message_id, measured_at, received_at, 1, 'valid', 21.5
FROM telemetry.ingested_messages;

INSERT INTO telemetry.latest_measurements
SELECT device_id, measurement_type_id, room_id, message_id, value, quality, measured_at, received_at
FROM telemetry.measurements;
