SELECT pg_temp.reject('23505', $$UPDATE identity.users SET email='ada@EXAMPLE.test' WHERE first_name='Bob'$$);
SELECT pg_temp.reject('23503', $$INSERT INTO identity.user_roles VALUES (gen_random_uuid(), gen_random_uuid())$$);
SELECT pg_temp.reject('23505', $$INSERT INTO devices.devices (serial_number,name) VALUES ('unit-01','duplicate')$$);
SELECT pg_temp.reject('23514', $$UPDATE rooms.rooms SET capacity=-1$$);
SELECT pg_temp.reject('23505', $$UPDATE rooms.rooms SET code='A' WHERE code='B'$$);
SELECT pg_temp.reject('23514', $$INSERT INTO identity.sessions (user_id, token_hash, expires_at)
    SELECT id, 'digest', now() FROM identity.users LIMIT 1$$);
SELECT pg_temp.reject('23P01', $$INSERT INTO devices.device_assignments (device_id,room_id,assigned_from)
    SELECT device_id, room_id, '2025-01-01Z' FROM devices.device_assignments$$);
UPDATE devices.device_assignments SET assigned_until='2024-06-01Z';
SELECT pg_temp.reject('23P01', $$INSERT INTO devices.device_assignments (device_id,room_id,assigned_from,assigned_until)
    SELECT device_id, room_id, '2023-12-01Z','2024-01-02Z' FROM devices.device_assignments$$);
SELECT pg_temp.reject('23514', $$UPDATE devices.device_assignments SET assigned_until=assigned_from$$);
INSERT INTO devices.devices (serial_number, name) VALUES ('unit-02', 'Second');
INSERT INTO devices.device_assignments (device_id, room_id, assigned_from)
SELECT d.id, r.id, '2024-01-01Z' FROM devices.devices d CROSS JOIN rooms.rooms r
WHERE d.serial_number='unit-02' AND r.code='A';

-- A single conditional update wins the reset-token claim.
INSERT INTO identity.password_reset_tokens (user_id,token_hash,expires_at)
SELECT id,'reset',now()+interval '1 hour' FROM identity.users WHERE first_name='Ada';
WITH claimed AS (
    UPDATE identity.password_reset_tokens SET used_at=now()
    WHERE token_hash='reset' AND used_at IS NULL AND expires_at>now() RETURNING user_id
)
SELECT pg_temp.verify((SELECT count(*)=1 FROM claimed), 'first token use');
WITH claimed AS (
    UPDATE identity.password_reset_tokens SET used_at=now()
    WHERE token_hash='reset' AND used_at IS NULL AND expires_at>now() RETURNING user_id
)
SELECT pg_temp.verify(NOT EXISTS (SELECT FROM claimed), 'second token use');
