-- Only valid samples contribute to extrema, sums and the denominator.
CREATE TABLE telemetry.measurement_hourly (
    room_id uuid NOT NULL,
    measurement_type_id smallint NOT NULL,
    bucket_start timestamptz NOT NULL,
    sample_count integer NOT NULL,
    missing_count integer NOT NULL DEFAULT 0,
    invalid_count integer NOT NULL DEFAULT 0,
    minimum double precision,
    maximum double precision,
    value_sum double precision,
    CONSTRAINT pk_measurement_hourly PRIMARY KEY (room_id, measurement_type_id, bucket_start),
    CONSTRAINT fk_measurement_hourly_room FOREIGN KEY (room_id) REFERENCES rooms.rooms ON DELETE RESTRICT,
    CONSTRAINT fk_measurement_hourly_type FOREIGN KEY (measurement_type_id)
        REFERENCES telemetry.measurement_types ON DELETE RESTRICT,
    CONSTRAINT chk_measurement_hourly_bucket CHECK (
        isfinite(bucket_start) AND date_trunc('hour', bucket_start, 'UTC') = bucket_start
    ),
    CONSTRAINT chk_measurement_hourly_counts CHECK (sample_count >= 0 AND missing_count >= 0 AND invalid_count >= 0),
    CONSTRAINT chk_measurement_hourly_statistics CHECK (
        (sample_count = 0 AND minimum IS NULL AND maximum IS NULL AND value_sum IS NULL)
        OR (sample_count > 0 AND minimum IS NOT NULL AND maximum IS NOT NULL AND value_sum IS NOT NULL
            AND minimum > '-Infinity' AND minimum <= maximum AND maximum < 'Infinity'
            AND value_sum > '-Infinity' AND value_sum < 'Infinity')
    )
);

CREATE TABLE telemetry.measurement_daily (
    room_id uuid NOT NULL,
    measurement_type_id smallint NOT NULL,
    bucket_start timestamptz NOT NULL,
    sample_count integer NOT NULL,
    missing_count integer NOT NULL DEFAULT 0,
    invalid_count integer NOT NULL DEFAULT 0,
    minimum double precision,
    maximum double precision,
    value_sum double precision,
    CONSTRAINT pk_measurement_daily PRIMARY KEY (room_id, measurement_type_id, bucket_start),
    CONSTRAINT fk_measurement_daily_room FOREIGN KEY (room_id) REFERENCES rooms.rooms ON DELETE RESTRICT,
    CONSTRAINT fk_measurement_daily_type FOREIGN KEY (measurement_type_id)
        REFERENCES telemetry.measurement_types ON DELETE RESTRICT,
    CONSTRAINT chk_measurement_daily_bucket CHECK (
        isfinite(bucket_start) AND date_trunc('day', bucket_start, 'UTC') = bucket_start
    ),
    CONSTRAINT chk_measurement_daily_counts CHECK (sample_count >= 0 AND missing_count >= 0 AND invalid_count >= 0),
    CONSTRAINT chk_measurement_daily_statistics CHECK (
        (sample_count = 0 AND minimum IS NULL AND maximum IS NULL AND value_sum IS NULL)
        OR (sample_count > 0 AND minimum IS NOT NULL AND maximum IS NOT NULL AND value_sum IS NOT NULL
            AND minimum > '-Infinity' AND minimum <= maximum AND maximum < 'Infinity'
            AND value_sum > '-Infinity' AND value_sum < 'Infinity')
    )
);
