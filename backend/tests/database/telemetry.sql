SET TIME ZONE 'America/Los_Angeles';
SELECT telemetry.ensure_measurement_week('2024-01-07');
SELECT telemetry.ensure_measurement_week('2024-01-08');
SELECT pg_temp.verify((SELECT tableoid = 'telemetry.measurements_20240101'::regclass FROM telemetry.measurements),
    'Monday 00:00 UTC in the correct week');
SELECT pg_temp.reject('23505', $$INSERT INTO telemetry.ingested_messages SELECT * FROM telemetry.ingested_messages$$);
SELECT pg_temp.reject('23505', $$INSERT INTO telemetry.measurements
    (device_id,room_id,message_id,measured_at,received_at,measurement_type_id,quality,value)
    SELECT device_id,room_id,message_id,measured_at,received_at,1,'valid',22 FROM telemetry.ingested_messages$$);
SELECT pg_temp.reject('23503', $$UPDATE telemetry.measurements SET room_id=(SELECT id FROM rooms.rooms WHERE code='B')$$);
SELECT pg_temp.reject('23503', $$UPDATE telemetry.latest_measurements SET measured_at=measured_at + interval '1 minute'$$);
SELECT pg_temp.reject('23503', $$UPDATE telemetry.measurements SET device_id=gen_random_uuid()$$);
SELECT pg_temp.reject('23503', $$UPDATE telemetry.measurements SET message_id='unknown'$$);
SELECT pg_temp.reject('23503', $$INSERT INTO telemetry.ingested_messages
    (device_id,message_id,assignment_id,room_id,schema_version,payload_hash,measured_at,received_at)
    SELECT device_id,'wrong',id,(SELECT id FROM rooms.rooms WHERE code='B'),1,'x',assigned_from,now()
    FROM devices.device_assignments$$);
SELECT pg_temp.reject('23514', $$UPDATE telemetry.measurements SET value='NaN'$$);
SELECT pg_temp.reject('23514', $$UPDATE telemetry.latest_measurements SET value='-Infinity'$$);
SELECT pg_temp.reject('23514', $$UPDATE telemetry.measurements SET value='Infinity'$$);
SELECT pg_temp.reject('23514', $$UPDATE telemetry.measurements SET measurement_type_id=2,value=101$$);
SELECT pg_temp.reject('23514', $$UPDATE telemetry.measurements SET quality='missing',value=0$$);

-- The FK could succeed at statement end even though no bounds were visible at insert.
SELECT pg_temp.reject('23503', $$
    WITH raw AS (
        INSERT INTO telemetry.measurements
            (device_id,room_id,message_id,measured_at,received_at,measurement_type_id,quality,value)
        SELECT device_id,room_id,message_id,measured_at,received_at,5,'valid',300 FROM telemetry.ingested_messages
        RETURNING measurement_type_id
    )
    INSERT INTO telemetry.measurement_types (id,code,name,unit,valid_min,valid_max)
    SELECT measurement_type_id,'test','Test','%',0,100 FROM raw
$$);

-- A tie is broken by message key. The delayed third insert must not displace m2.
INSERT INTO telemetry.ingested_messages
    (device_id,message_id,assignment_id,room_id,schema_version,payload_hash,measured_at,received_at)
SELECT device_id, msg, id, room_id, 1, 'hash', ts::timestamptz, '2024-01-09Z'
FROM devices.device_assignments CROSS JOIN (VALUES
    ('m2','2024-01-08Z'), ('m0','2024-01-08Z'), ('m3','2024-01-07Z')
) AS delayed(msg, ts);
INSERT INTO telemetry.measurements
    (device_id,room_id,message_id,measured_at,received_at,measurement_type_id,quality,value)
SELECT device_id,room_id,message_id,measured_at,received_at,1,'missing',NULL
FROM telemetry.ingested_messages WHERE message_id <> 'm1';
DO $$
DECLARE
    msg text;
BEGIN
    FOREACH msg IN ARRAY ARRAY['m2','m0','m3'] LOOP
        INSERT INTO telemetry.latest_measurements AS l
        SELECT device_id,measurement_type_id,room_id,message_id,value,quality,measured_at,received_at
        FROM telemetry.measurements WHERE message_id=msg
        ON CONFLICT (device_id,measurement_type_id) DO UPDATE SET
            (room_id,message_id,value,quality,measured_at,received_at) =
            (excluded.room_id,excluded.message_id,excluded.value,excluded.quality,excluded.measured_at,excluded.received_at)
        WHERE (excluded.measured_at,excluded.message_id) > (l.measured_at,l.message_id);
    END LOOP;
END;
$$;
SELECT pg_temp.verify((SELECT message_id='m2' AND value IS NULL FROM telemetry.latest_measurements), 'latest ordering');
SELECT pg_temp.verify((SELECT count(*)=2 FROM telemetry.measurements_20240108), 'second week routing');
SELECT pg_temp.reject('23514', $$UPDATE devices.device_assignments SET assigned_until='2024-01-08Z'$$);
UPDATE devices.device_assignments SET assigned_until='2024-01-09Z';
INSERT INTO devices.device_assignments (device_id,room_id,assigned_from)
SELECT d.id,r.id,'2024-01-09Z' FROM devices.devices d CROSS JOIN rooms.rooms r WHERE r.code='B';
UPDATE rooms.rooms SET archived_at=now() WHERE code='A';
SELECT pg_temp.verify((SELECT count(*)=4 FROM telemetry.measurements m JOIN rooms.rooms r ON r.id=m.room_id
    WHERE r.code='A' AND r.archived_at IS NOT NULL), 'archived room history');
SELECT pg_temp.reject('23503', $$INSERT INTO telemetry.ingested_messages
    (device_id,message_id,assignment_id,room_id,schema_version,payload_hash,measured_at,received_at)
    SELECT device_id,'boundary',id,room_id,1,'x',assigned_until,now()
    FROM devices.device_assignments WHERE assigned_until IS NOT NULL$$);
SELECT pg_temp.reject('23514', $$INSERT INTO telemetry.measurement_hourly (room_id,measurement_type_id,bucket_start,sample_count)
    SELECT id,1,'2024-01-01 10:30Z',0 FROM rooms.rooms$$);
SELECT pg_temp.reject('23514', $$INSERT INTO telemetry.measurement_daily (room_id,measurement_type_id,bucket_start,sample_count)
    SELECT id,1,'2024-01-01Z',1 FROM rooms.rooms$$);

-- Only in this disposable database. Losing raw data must not lose the retry key.
DROP TABLE telemetry.measurements_20240101;
SELECT pg_temp.reject('23505', $$INSERT INTO telemetry.ingested_messages
    SELECT * FROM telemetry.ingested_messages WHERE message_id='m1'$$);

-- Retry paths compare the stored digest only after losing the unique-key race.
WITH retried AS (
    INSERT INTO telemetry.ingested_messages
    SELECT * FROM telemetry.ingested_messages WHERE message_id='m1'
    ON CONFLICT (device_id, message_id) DO NOTHING RETURNING 1
)
SELECT pg_temp.verify(NOT EXISTS (SELECT FROM retried), 'retry claimed an existing key');
SELECT pg_temp.verify((SELECT payload_hash = 'hash'::bytea AND payload_hash <> 'conflict'::bytea
    FROM telemetry.ingested_messages WHERE message_id='m1'), 'retry versus conflicting digest');
