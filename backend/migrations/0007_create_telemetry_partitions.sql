-- Administrative, invoker rights only. The argument is a UTC date in the desired week.
CREATE FUNCTION telemetry.ensure_measurement_week(day_in_week date) RETURNS void
LANGUAGE plpgsql STRICT
SET search_path = pg_catalog
SET timezone = 'UTC'
SET datestyle = 'ISO, YMD'
AS $$
DECLARE
    monday date := date_trunc('week', day_in_week::timestamp)::date;
    child text := 'measurements_' || to_char(monday, 'YYYYMMDD');
    bounds text := format('FOR VALUES FROM (%L) TO (%L)', monday::timestamptz, (monday + 7)::timestamptz);
BEGIN
    IF NOT isfinite(day_in_week) THEN
        RAISE EXCEPTION 'Expected a finite UTC date';
    END IF;
    -- Serialize concurrent maintainers without locking the parent on the common no-op path.
    PERFORM pg_advisory_xact_lock('telemetry.measurements'::regclass::integer, monday - DATE '2000-01-01');
    IF NOT EXISTS (
        SELECT 1 FROM pg_inherits i JOIN pg_class c ON c.oid = i.inhrelid
        WHERE i.inhparent = 'telemetry.measurements'::regclass
          AND c.oid = to_regclass(format('telemetry.%I', child))
          AND pg_get_expr(c.relpartbound, c.oid) = bounds
    ) THEN
        EXECUTE format('CREATE TABLE telemetry.%I PARTITION OF telemetry.measurements %s', child, bounds);
    END IF;
END;
$$;

REVOKE EXECUTE ON FUNCTION telemetry.ensure_measurement_week(date) FROM PUBLIC;

-- Bootstrap the previous, current and next four weeks relative to migration time.
SELECT telemetry.ensure_measurement_week((now() AT TIME ZONE 'UTC')::date + 7 * offset_weeks)
FROM generate_series(-1, 4) AS offsets(offset_weeks);
