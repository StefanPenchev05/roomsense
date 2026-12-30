-- A BEFORE trigger may run before another part of the same statement creates
-- the referenced row. A foreign key alone would then pass at statement end.
CREATE OR REPLACE FUNCTION alerts.check_rule_scope() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    scope_room uuid;
BEGIN
    SELECT room_id INTO scope_room FROM alerts.rule_versions
    WHERE rule_id = NEW.rule_id AND version = NEW.rule_version;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'A visible alert rule version is required'
            USING ERRCODE = '23503', CONSTRAINT = 'fk_alerts_version';
    END IF;
    IF scope_room IS NOT NULL AND scope_room <> NEW.room_id THEN
        RAISE EXCEPTION 'Alert room outside rule scope' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION telemetry.check_physical_bounds() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    lower_bound double precision;
    upper_bound double precision;
BEGIN
    SELECT valid_min, valid_max INTO lower_bound, upper_bound
    FROM telemetry.measurement_types WHERE id = NEW.measurement_type_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'A visible measurement type is required' USING ERRCODE = '23503';
    END IF;
    IF NEW.value < lower_bound OR NEW.value > upper_bound THEN
        RAISE EXCEPTION 'Measurement outside physical bounds' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$$;
