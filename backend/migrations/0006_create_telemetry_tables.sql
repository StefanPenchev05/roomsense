CREATE TABLE telemetry.ingested_messages (
    device_id uuid NOT NULL,
    message_id text COLLATE "C" NOT NULL,
    assignment_id uuid NOT NULL,
    room_id uuid NOT NULL,
    schema_version integer NOT NULL,
    payload_hash bytea NOT NULL,
    measured_at timestamptz NOT NULL,
    time_source text NOT NULL DEFAULT 'device',
    received_at timestamptz NOT NULL,
    persisted_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    CONSTRAINT pk_ingested_messages PRIMARY KEY (device_id, message_id),
    CONSTRAINT fk_ingested_messages_assignment FOREIGN KEY (assignment_id)
        REFERENCES devices.device_assignments ON DELETE RESTRICT,
    -- Composite FK target for both raw and current rows. Device/time also supports assignment closure.
    CONSTRAINT uq_ingested_messages_origin UNIQUE (device_id, measured_at, room_id, message_id, received_at),
    CONSTRAINT chk_ingested_messages_key CHECK (btrim(message_id) <> ''),
    CONSTRAINT chk_ingested_messages_version CHECK (schema_version > 0),
    CONSTRAINT chk_ingested_messages_digest CHECK (octet_length(payload_hash) > 0),
    CONSTRAINT chk_ingested_messages_time CHECK (
        isfinite(measured_at) AND isfinite(received_at)
        AND (time_source = 'device' OR (time_source = 'server' AND measured_at = received_at))
    )
);

CREATE INDEX idx_ingested_messages_received_at ON telemetry.ingested_messages (received_at);
COMMENT ON TABLE telemetry.ingested_messages IS
    'Durable per-device retry keys. Retain across raw partition retirement.';

-- Validate once per new envelope. Lock against concurrent closure until commit.
CREATE FUNCTION telemetry.check_assignment() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    PERFORM 1 FROM devices.device_assignments
    WHERE id = NEW.assignment_id AND device_id = NEW.device_id AND room_id = NEW.room_id
      AND tstzrange(assigned_from, assigned_until, '[)') @> NEW.measured_at
    FOR SHARE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'No matching device assignment at measurement time'
            USING ERRCODE = '23503', CONSTRAINT = 'fk_ingested_messages_assignment';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER check_assignment AFTER INSERT ON telemetry.ingested_messages
    FOR EACH ROW EXECUTE FUNCTION telemetry.check_assignment();

CREATE FUNCTION telemetry.protect_message() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'Ingested messages are append-only' USING ERRCODE = '23514';
END;
$$;

CREATE TRIGGER protect_message BEFORE UPDATE OR DELETE ON telemetry.ingested_messages
    FOR EACH ROW EXECUTE FUNCTION telemetry.protect_message();

-- Move a device by closing its interval and adding a row, never by rewriting the room.
CREATE FUNCTION devices.protect_assignment_history() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF (NEW.id, NEW.device_id, NEW.room_id, NEW.assigned_from)
        IS DISTINCT FROM (OLD.id, OLD.device_id, OLD.room_id, OLD.assigned_from)
        OR (NEW.assigned_until IS NOT NULL AND EXISTS (
            SELECT 1 FROM telemetry.ingested_messages
            WHERE device_id = OLD.device_id AND measured_at >= NEW.assigned_until
              AND assignment_id = OLD.id
        ))
    THEN
        RAISE EXCEPTION 'Assignment change would rewrite history' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER protect_assignment_history BEFORE UPDATE ON devices.device_assignments
    FOR EACH ROW EXECUTE FUNCTION devices.protect_assignment_history();

CREATE TABLE telemetry.measurements (
    id bigint GENERATED ALWAYS AS IDENTITY,
    measured_at timestamptz NOT NULL,
    device_id uuid NOT NULL,
    room_id uuid NOT NULL,
    message_id text COLLATE "C" NOT NULL,
    measurement_type_id smallint NOT NULL,
    value double precision,
    quality text NOT NULL,
    received_at timestamptz NOT NULL,
    -- One sample per channel per message. The origin FK fixes the partition key.
    CONSTRAINT pk_measurements PRIMARY KEY (device_id, message_id, measurement_type_id, measured_at),
    CONSTRAINT fk_measurements_message FOREIGN KEY (device_id, measured_at, room_id, message_id, received_at)
        REFERENCES telemetry.ingested_messages (device_id, measured_at, room_id, message_id, received_at)
        ON DELETE RESTRICT,
    CONSTRAINT fk_measurements_type FOREIGN KEY (measurement_type_id)
        REFERENCES telemetry.measurement_types ON DELETE RESTRICT,
    CONSTRAINT chk_measurements_quality CHECK (
        (quality = 'valid' AND value IS NOT NULL AND value > '-Infinity' AND value < 'Infinity')
        OR (quality IN ('missing', 'invalid') AND value IS NULL)
    )
) PARTITION BY RANGE (measured_at);

CREATE INDEX idx_measurements_room_id_measurement_type_id_measured_at
    ON telemetry.measurements (room_id, measurement_type_id, measured_at DESC);
CREATE INDEX idx_measurements_device_id_measurement_type_id_measured_at
    ON telemetry.measurements (device_id, measurement_type_id, measured_at DESC);

CREATE TABLE telemetry.latest_measurements (
    device_id uuid NOT NULL,
    measurement_type_id smallint NOT NULL,
    room_id uuid NOT NULL,
    message_id text COLLATE "C" NOT NULL,
    value double precision,
    quality text NOT NULL,
    measured_at timestamptz NOT NULL,
    received_at timestamptz NOT NULL,
    CONSTRAINT pk_latest_measurements PRIMARY KEY (device_id, measurement_type_id),
    CONSTRAINT fk_latest_measurements_message FOREIGN KEY (device_id, measured_at, room_id, message_id, received_at)
        REFERENCES telemetry.ingested_messages (device_id, measured_at, room_id, message_id, received_at)
        ON DELETE RESTRICT,
    CONSTRAINT fk_latest_measurements_type FOREIGN KEY (measurement_type_id)
        REFERENCES telemetry.measurement_types ON DELETE RESTRICT,
    CONSTRAINT chk_latest_measurements_quality CHECK (
        (quality = 'valid' AND value IS NOT NULL AND value > '-Infinity' AND value < 'Infinity')
        OR (quality IN ('missing', 'invalid') AND value IS NULL)
    )
);

CREATE INDEX idx_latest_measurements_room_id_measurement_type_id
    ON telemetry.latest_measurements (room_id, measurement_type_id);

-- CHECK constraints cannot consult the channel catalogue.
CREATE FUNCTION telemetry.check_physical_bounds() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM telemetry.measurement_types
        WHERE id = NEW.measurement_type_id AND (NEW.value < valid_min OR NEW.value > valid_max)
    ) THEN
        RAISE EXCEPTION 'Measurement outside physical bounds' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER check_physical_bounds BEFORE INSERT OR UPDATE ON telemetry.measurements
    FOR EACH ROW WHEN (NEW.value IS NOT NULL) EXECUTE FUNCTION telemetry.check_physical_bounds();
CREATE TRIGGER check_physical_bounds BEFORE INSERT OR UPDATE ON telemetry.latest_measurements
    FOR EACH ROW WHEN (NEW.value IS NOT NULL) EXECUTE FUNCTION telemetry.check_physical_bounds();
