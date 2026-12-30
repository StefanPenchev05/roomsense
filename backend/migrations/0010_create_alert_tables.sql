CREATE TABLE alerts.rules (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    name text NOT NULL,
    enabled boolean NOT NULL DEFAULT true,
    CONSTRAINT pk_rules PRIMARY KEY (id),
    CONSTRAINT chk_rules_name CHECK (btrim(name) <> '')
);

CREATE TABLE alerts.rule_versions (
    rule_id uuid NOT NULL,
    version integer NOT NULL,
    room_id uuid,
    measurement_type_id smallint NOT NULL,
    severity text NOT NULL,
    operator text NOT NULL,
    threshold double precision NOT NULL,
    duration_seconds integer NOT NULL DEFAULT 0,
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT pk_rule_versions PRIMARY KEY (rule_id, version),
    CONSTRAINT fk_rule_versions_rule FOREIGN KEY (rule_id) REFERENCES alerts.rules ON DELETE RESTRICT,
    CONSTRAINT fk_rule_versions_room FOREIGN KEY (room_id) REFERENCES rooms.rooms ON DELETE RESTRICT,
    CONSTRAINT fk_rule_versions_type FOREIGN KEY (measurement_type_id)
        REFERENCES telemetry.measurement_types ON DELETE RESTRICT,
    CONSTRAINT chk_rule_versions_version CHECK (version > 0),
    CONSTRAINT chk_rule_versions_severity CHECK (severity IN ('info', 'warning', 'critical')),
    CONSTRAINT chk_rule_versions_operator CHECK (operator IN ('<', '<=', '>', '>=')),
    CONSTRAINT chk_rule_versions_threshold CHECK (threshold > '-Infinity' AND threshold < 'Infinity'),
    CONSTRAINT chk_rule_versions_duration CHECK (duration_seconds >= 0)
);

COMMENT ON COLUMN alerts.rule_versions.room_id IS 'NULL denotes a global rule applicable to any room.';

CREATE TABLE alerts.alerts (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    rule_id uuid NOT NULL,
    rule_version integer NOT NULL,
    room_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    resolved_at timestamptz,
    resolution_reason text,
    CONSTRAINT pk_alerts PRIMARY KEY (id),
    CONSTRAINT fk_alerts_version FOREIGN KEY (rule_id, rule_version) REFERENCES alerts.rule_versions ON DELETE RESTRICT,
    CONSTRAINT fk_alerts_room FOREIGN KEY (room_id) REFERENCES rooms.rooms ON DELETE RESTRICT,
    CONSTRAINT chk_alerts_resolution CHECK (
        (resolved_at IS NULL AND resolution_reason IS NULL)
        OR (resolved_at IS NOT NULL AND resolved_at >= created_at)
    )
);

-- A revised rule must resolve its previous open incident before opening another.
CREATE UNIQUE INDEX uq_alerts_room_id_rule_id ON alerts.alerts (room_id, rule_id) WHERE resolved_at IS NULL;

CREATE FUNCTION alerts.check_rule_scope() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM alerts.rule_versions
               WHERE rule_id = NEW.rule_id AND version = NEW.rule_version AND room_id <> NEW.room_id) THEN
        RAISE EXCEPTION 'Alert room outside rule scope' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER check_rule_scope BEFORE INSERT OR UPDATE OF rule_id, rule_version, room_id ON alerts.alerts
    FOR EACH ROW EXECUTE FUNCTION alerts.check_rule_scope();

CREATE FUNCTION alerts.protect_rule_version() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'Create a new alert rule version' USING ERRCODE = '23514';
END;
$$;

CREATE TRIGGER protect_rule_version BEFORE UPDATE OR DELETE ON alerts.rule_versions
    FOR EACH ROW EXECUTE FUNCTION alerts.protect_rule_version();

CREATE TABLE alerts.acknowledgements (
    alert_id uuid NOT NULL,
    user_id uuid NOT NULL,
    acknowledged_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT pk_acknowledgements PRIMARY KEY (alert_id, user_id),
    CONSTRAINT fk_acknowledgements_alert FOREIGN KEY (alert_id) REFERENCES alerts.alerts ON DELETE RESTRICT,
    CONSTRAINT fk_acknowledgements_user FOREIGN KEY (user_id) REFERENCES identity.users ON DELETE RESTRICT
);
