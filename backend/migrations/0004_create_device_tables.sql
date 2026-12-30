CREATE TABLE devices.devices (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    serial_number text NOT NULL,
    name text NOT NULL,
    hardware_model text,
    firmware_version text,
    status text NOT NULL DEFAULT 'active',
    registered_at timestamptz NOT NULL DEFAULT now(),
    deactivated_at timestamptz,
    CONSTRAINT pk_devices PRIMARY KEY (id),
    CONSTRAINT uq_devices_serial_number UNIQUE (serial_number),
    CONSTRAINT chk_devices_labels CHECK (btrim(serial_number) <> '' AND btrim(name) <> ''),
    CONSTRAINT chk_devices_status CHECK (
        (status = 'active' AND deactivated_at IS NULL)
        OR (status = 'inactive' AND deactivated_at IS NOT NULL AND deactivated_at >= registered_at)
    )
);

CREATE TABLE devices.device_credentials (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    device_id uuid NOT NULL,
    credential_hash bytea NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    expires_at timestamptz,
    revoked_at timestamptz,
    CONSTRAINT pk_device_credentials PRIMARY KEY (id),
    CONSTRAINT fk_device_credentials_device FOREIGN KEY (device_id) REFERENCES devices.devices ON DELETE RESTRICT,
    CONSTRAINT uq_device_credentials_credential_hash UNIQUE (credential_hash),
    CONSTRAINT chk_device_credentials_digest CHECK (octet_length(credential_hash) > 0),
    CONSTRAINT chk_device_credentials_expiry CHECK (isfinite(expires_at) AND expires_at > created_at),
    CONSTRAINT chk_device_credentials_revocation CHECK (revoked_at >= created_at)
);

CREATE INDEX idx_device_credentials_device_id ON devices.device_credentials (device_id);

CREATE TABLE devices.device_assignments (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    device_id uuid NOT NULL,
    room_id uuid NOT NULL,
    assigned_from timestamptz NOT NULL,
    assigned_until timestamptz,
    CONSTRAINT pk_device_assignments PRIMARY KEY (id),
    CONSTRAINT fk_device_assignments_device FOREIGN KEY (device_id) REFERENCES devices.devices ON DELETE RESTRICT,
    CONSTRAINT fk_device_assignments_room FOREIGN KEY (room_id) REFERENCES rooms.rooms ON DELETE RESTRICT,
    CONSTRAINT chk_device_assignments_interval CHECK (
        isfinite(assigned_from) AND (assigned_until IS NULL
            OR (isfinite(assigned_until) AND assigned_until > assigned_from))
    ),
    -- NULL gives an unbounded upper end. Two open intervals always overlap.
    CONSTRAINT excl_device_assignments_overlap EXCLUDE USING gist (
        device_id WITH =, tstzrange(assigned_from, assigned_until, '[)') WITH &&
    )
);

CREATE INDEX idx_device_assignments_room_id ON devices.device_assignments (room_id);

CREATE TABLE devices.device_activity (
    device_id uuid NOT NULL,
    last_seen_at timestamptz NOT NULL,
    last_measurement_at timestamptz,
    CONSTRAINT pk_device_activity PRIMARY KEY (device_id),
    CONSTRAINT fk_device_activity_device FOREIGN KEY (device_id) REFERENCES devices.devices ON DELETE CASCADE
);
