CREATE TABLE rooms.buildings (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    name text NOT NULL,
    code text NOT NULL,
    address text,
    CONSTRAINT pk_buildings PRIMARY KEY (id),
    CONSTRAINT uq_buildings_code UNIQUE (code),
    CONSTRAINT chk_buildings_labels CHECK (btrim(name) <> '' AND btrim(code) <> '')
);

CREATE TABLE rooms.rooms (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    building_id uuid NOT NULL,
    code text NOT NULL,
    name text NOT NULL,
    floor text,
    capacity integer,
    room_type text,
    description text,
    archived_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT pk_rooms PRIMARY KEY (id),
    CONSTRAINT fk_rooms_building FOREIGN KEY (building_id) REFERENCES rooms.buildings ON DELETE RESTRICT,
    CONSTRAINT uq_rooms_building_id_code UNIQUE (building_id, code),
    CONSTRAINT chk_rooms_labels CHECK (btrim(code) <> '' AND btrim(name) <> ''),
    CONSTRAINT chk_rooms_capacity CHECK (capacity >= 0),
    CONSTRAINT chk_rooms_updated CHECK (updated_at >= created_at),
    CONSTRAINT chk_rooms_archive CHECK (archived_at >= created_at)
);

COMMENT ON COLUMN rooms.rooms.capacity IS 'NULL means the inventory has no verified seat count.';

CREATE TABLE rooms.facilities (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    code text NOT NULL,
    name text NOT NULL,
    category text NOT NULL,
    CONSTRAINT pk_facilities PRIMARY KEY (id),
    CONSTRAINT uq_facilities_code UNIQUE (code),
    CONSTRAINT chk_facilities_labels CHECK (btrim(code) <> '' AND btrim(name) <> '' AND btrim(category) <> '')
);

CREATE TABLE rooms.room_facilities (
    room_id uuid NOT NULL,
    facility_id uuid NOT NULL,
    quantity integer NOT NULL DEFAULT 1,
    source text NOT NULL DEFAULT 'manual',
    synced_at timestamptz,
    CONSTRAINT pk_room_facilities PRIMARY KEY (room_id, facility_id),
    CONSTRAINT fk_room_facilities_room FOREIGN KEY (room_id) REFERENCES rooms.rooms ON DELETE RESTRICT,
    CONSTRAINT fk_room_facilities_facility FOREIGN KEY (facility_id) REFERENCES rooms.facilities ON DELETE RESTRICT,
    CONSTRAINT chk_room_facilities_quantity CHECK (quantity > 0),
    CONSTRAINT chk_room_facilities_source CHECK (btrim(source) <> '')
);

CREATE INDEX idx_room_facilities_facility_id_room_id ON rooms.room_facilities (facility_id, room_id);
