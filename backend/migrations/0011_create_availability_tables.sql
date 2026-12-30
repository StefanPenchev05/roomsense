CREATE TABLE availability.calendar_sources (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    provider text NOT NULL,
    external_source_id text NOT NULL,
    CONSTRAINT pk_calendar_sources PRIMARY KEY (id),
    CONSTRAINT uq_calendar_sources_provider_external_source_id UNIQUE (provider, external_source_id),
    CONSTRAINT chk_calendar_sources_keys CHECK (btrim(provider) <> '' AND btrim(external_source_id) <> '')
);

CREATE TABLE availability.room_calendars (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    source_id uuid NOT NULL,
    room_id uuid NOT NULL,
    external_calendar_id text NOT NULL,
    CONSTRAINT pk_room_calendars PRIMARY KEY (id),
    CONSTRAINT fk_room_calendars_source FOREIGN KEY (source_id)
        REFERENCES availability.calendar_sources ON DELETE RESTRICT,
    CONSTRAINT fk_room_calendars_room FOREIGN KEY (room_id) REFERENCES rooms.rooms ON DELETE RESTRICT,
    CONSTRAINT uq_room_calendars_source_id_external_calendar_id UNIQUE (source_id, external_calendar_id),
    CONSTRAINT chk_room_calendars_key CHECK (btrim(external_calendar_id) <> '')
);

CREATE INDEX idx_room_calendars_room_id ON availability.room_calendars (room_id);

CREATE TABLE availability.calendar_events (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    calendar_id uuid NOT NULL,
    external_event_id text NOT NULL,
    starts_at timestamptz NOT NULL,
    ends_at timestamptz NOT NULL,
    status text NOT NULL,
    external_updated_at timestamptz,
    synced_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT pk_calendar_events PRIMARY KEY (id),
    CONSTRAINT fk_calendar_events_calendar FOREIGN KEY (calendar_id)
        REFERENCES availability.room_calendars ON DELETE RESTRICT,
    CONSTRAINT uq_calendar_events_calendar_id_external_event_id UNIQUE (calendar_id, external_event_id),
    CONSTRAINT chk_calendar_events_key CHECK (btrim(external_event_id) <> ''),
    CONSTRAINT chk_calendar_events_interval CHECK (isfinite(starts_at) AND isfinite(ends_at) AND starts_at < ends_at),
    CONSTRAINT chk_calendar_events_status CHECK (status IN ('confirmed', 'tentative', 'cancelled'))
);

-- A lookup index, deliberately allowing conflicting provider reservations.
CREATE INDEX idx_calendar_events_calendar_id_interval ON availability.calendar_events
    USING gist (calendar_id, tstzrange(starts_at, ends_at, '[)')) WHERE status <> 'cancelled';

CREATE TABLE availability.sync_state (
    calendar_id uuid NOT NULL,
    cursor_token text,
    last_attempt_at timestamptz NOT NULL,
    last_success_at timestamptz,
    last_error text,
    failure_count integer NOT NULL DEFAULT 0,
    coverage_start timestamptz,
    coverage_end timestamptz,
    CONSTRAINT pk_sync_state PRIMARY KEY (calendar_id),
    CONSTRAINT fk_sync_state_calendar FOREIGN KEY (calendar_id)
        REFERENCES availability.room_calendars ON DELETE RESTRICT,
    CONSTRAINT chk_sync_state_failures CHECK (failure_count >= 0 AND (failure_count = 0) = (last_error IS NULL)),
    CONSTRAINT chk_sync_state_coverage CHECK (
        (coverage_start IS NULL AND coverage_end IS NULL)
        OR (last_success_at IS NOT NULL AND coverage_start IS NOT NULL AND coverage_end IS NOT NULL
            AND coverage_start < coverage_end)
    )
);
