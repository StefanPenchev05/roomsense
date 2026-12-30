CREATE TABLE telemetry.measurement_types (
    id smallint NOT NULL,
    code text NOT NULL,
    name text NOT NULL,
    unit text NOT NULL,
    valid_min double precision,
    valid_max double precision,
    CONSTRAINT pk_measurement_types PRIMARY KEY (id),
    CONSTRAINT uq_measurement_types_code UNIQUE (code),
    CONSTRAINT chk_measurement_types_labels CHECK (btrim(code) <> '' AND btrim(name) <> '' AND btrim(unit) <> ''),
    CONSTRAINT chk_measurement_types_bounds CHECK (
        (valid_min IS NULL OR (valid_min > '-Infinity' AND valid_min < 'Infinity'))
        AND (valid_max IS NULL OR (valid_max > '-Infinity' AND valid_max < 'Infinity'))
        AND (valid_min IS NULL OR valid_max IS NULL OR valid_min < valid_max)
    )
);

-- v1 wire keys in desktop Metric order. Only physical bounds, no comfort or safety policy.
INSERT INTO telemetry.measurement_types (id, code, name, unit, valid_min, valid_max) VALUES
    (1, 'temperature_c', 'Temperature', '°C', -273.15, NULL),
    (2, 'humidity_pct', 'Relative humidity', '%', 0, 100),
    (3, 'co2_ppm', 'Carbon dioxide', 'ppm', 0, 1000000),
    (4, 'sound_dba', 'A-weighted sound level', 'dBA', NULL, NULL);
