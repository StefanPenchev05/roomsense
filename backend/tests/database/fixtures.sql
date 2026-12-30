INSERT INTO identity.users (id, email, password_hash, first_name, last_name) VALUES
    ('00000000-0000-0000-0000-000000000001', 'Ada@example.test', 'fake', 'Ada', 'One'),
    ('00000000-0000-0000-0000-000000000002', 'bob@example.test', 'fake', 'Bob', 'Two');
INSERT INTO rooms.buildings (name, code) VALUES ('Test', 'T');
INSERT INTO rooms.rooms (id, building_id, code, name)
SELECT room_id::uuid, id, label, label FROM rooms.buildings CROSS JOIN (VALUES
    ('00000000-0000-0000-0000-000000000011', 'A'),
    ('00000000-0000-0000-0000-000000000012', 'B')
) AS test_rooms(room_id, label);
INSERT INTO devices.devices (serial_number, name) VALUES ('unit-01', 'Synthetic');
INSERT INTO devices.device_assignments (device_id, room_id, assigned_from)
SELECT d.id, r.id, '2024-01-01Z' FROM devices.devices d CROSS JOIN rooms.rooms r WHERE r.code = 'A';

SELECT telemetry.ensure_measurement_week('2024-01-01');
