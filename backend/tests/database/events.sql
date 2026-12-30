INSERT INTO alerts.rules (name) VALUES ('Test');
INSERT INTO alerts.rule_versions (rule_id,version,room_id,measurement_type_id,severity,operator,threshold)
SELECT a.id,1,r.id,1,'info','>',1 FROM alerts.rules a CROSS JOIN rooms.rooms r WHERE code='A';
SELECT pg_temp.reject('23514', $$INSERT INTO alerts.alerts (rule_id,rule_version,room_id)
    SELECT a.id,1,r.id FROM alerts.rules a CROSS JOIN rooms.rooms r WHERE code='B'$$);
INSERT INTO alerts.alerts (rule_id,rule_version,room_id) SELECT rule_id,version,room_id FROM alerts.rule_versions;
INSERT INTO alerts.acknowledgements (alert_id,user_id) SELECT a.id,u.id FROM alerts.alerts a CROSS JOIN identity.users u;
SELECT pg_temp.reject('23505', $$INSERT INTO alerts.alerts (rule_id,rule_version,room_id)
    SELECT rule_id,version,room_id FROM alerts.rule_versions$$);
UPDATE alerts.alerts SET resolved_at=now();
INSERT INTO alerts.alerts (rule_id,rule_version,room_id) SELECT rule_id,version,room_id FROM alerts.rule_versions;
SELECT pg_temp.verify((SELECT count(*)=2 FROM alerts.acknowledgements), 'personal acknowledgements survive resolution');

-- A rule inserted after its incident in the same statement cannot bypass scope.
SELECT pg_temp.reject('23503', $$
    WITH incident AS (
        INSERT INTO alerts.alerts (rule_id,rule_version,room_id)
        SELECT a.id,2,r.id FROM alerts.rules a CROSS JOIN rooms.rooms r WHERE code='B'
        RETURNING rule_id
    )
    INSERT INTO alerts.rule_versions (rule_id,version,room_id,measurement_type_id,severity,operator,threshold)
    SELECT rule_id,2,r.id,1,'warning','>',1 FROM incident CROSS JOIN rooms.rooms r WHERE code='A'
$$);
-- An existing global rule still accepts the other room.
INSERT INTO alerts.rule_versions (rule_id,version,measurement_type_id,severity,operator,threshold)
SELECT id,2,1,'warning','>',1 FROM alerts.rules;
INSERT INTO alerts.alerts (rule_id,rule_version,room_id)
SELECT a.id,2,r.id FROM alerts.rules a CROSS JOIN rooms.rooms r WHERE code='B';

INSERT INTO availability.calendar_sources (provider,external_source_id) VALUES ('test','tenant');
INSERT INTO availability.room_calendars (source_id,room_id,external_calendar_id)
SELECT s.id,r.id,r.code FROM availability.calendar_sources s CROSS JOIN rooms.rooms r;
INSERT INTO availability.calendar_events (calendar_id,external_event_id,starts_at,ends_at,status)
SELECT id,'event','2024-01-01 09:00Z','2024-01-01 10:00Z','confirmed' FROM availability.room_calendars;
SELECT pg_temp.reject('23514', $$UPDATE availability.calendar_events SET ends_at=starts_at$$);
SELECT pg_temp.reject('23505', $$INSERT INTO availability.calendar_events
    (calendar_id,external_event_id,starts_at,ends_at,status)
    SELECT calendar_id,external_event_id,starts_at,ends_at,status FROM availability.calendar_events$$);
INSERT INTO availability.calendar_events (calendar_id,external_event_id,starts_at,ends_at,status)
SELECT id,'overlap','2024-01-01 09:30Z','2024-01-01 11:00Z','confirmed' FROM availability.room_calendars;
UPDATE availability.calendar_events SET status='cancelled' WHERE external_event_id='overlap';
SELECT pg_temp.verify(NOT EXISTS (
    SELECT FROM availability.calendar_events WHERE status <> 'cancelled'
      AND tstzrange(starts_at,ends_at,'[)') && tstzrange('2024-01-01 10:00Z','2024-01-01 10:30Z','[)')
), 'cancelled and adjacent events do not block');
