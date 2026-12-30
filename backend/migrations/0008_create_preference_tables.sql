CREATE TABLE preferences.profiles (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    user_id uuid NOT NULL,
    name text NOT NULL,
    is_active boolean NOT NULL DEFAULT false,
    is_default boolean NOT NULL DEFAULT false,
    archived_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT pk_profiles PRIMARY KEY (id),
    CONSTRAINT fk_profiles_user FOREIGN KEY (user_id) REFERENCES identity.users ON DELETE RESTRICT,
    CONSTRAINT uq_profiles_id_user_id UNIQUE (id, user_id),
    CONSTRAINT chk_profiles_name CHECK (name = btrim(name) AND length(name) BETWEEN 1 AND 60),
    CONSTRAINT chk_profiles_archive CHECK (archived_at IS NULL OR (NOT is_active AND NOT is_default))
);

CREATE UNIQUE INDEX uq_profiles_user_id_name ON preferences.profiles (user_id, lower(name))
    WHERE archived_at IS NULL;
CREATE UNIQUE INDEX uq_profiles_user_id_active ON preferences.profiles (user_id) WHERE is_active;
CREATE UNIQUE INDEX uq_profiles_user_id_default ON preferences.profiles (user_id) WHERE is_default;

CREATE TABLE preferences.profile_versions (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    profile_id uuid NOT NULL,
    user_id uuid NOT NULL,
    version integer NOT NULL,
    description text,
    student_count integer NOT NULL,
    minimum_capacity integer NOT NULL,
    flexibility text NOT NULL DEFAULT 'balanced',
    created_at timestamptz NOT NULL DEFAULT now(),
    published_at timestamptz,
    CONSTRAINT pk_profile_versions PRIMARY KEY (id),
    CONSTRAINT fk_profile_versions_profile FOREIGN KEY (profile_id, user_id)
        REFERENCES preferences.profiles (id, user_id) ON DELETE RESTRICT,
    CONSTRAINT uq_profile_versions_profile_id_version UNIQUE (profile_id, version),
    CONSTRAINT uq_profile_versions_id_user_id UNIQUE (id, user_id),
    CONSTRAINT chk_profile_versions_version CHECK (version > 0),
    CONSTRAINT chk_profile_versions_capacity CHECK (student_count > 0 AND minimum_capacity >= student_count),
    CONSTRAINT chk_profile_versions_flexibility CHECK (flexibility IN ('close', 'balanced', 'flexible')),
    CONSTRAINT chk_profile_versions_publication CHECK (published_at >= created_at)
);

CREATE TABLE preferences.environmental_targets (
    profile_version_id uuid NOT NULL,
    measurement_type_id smallint NOT NULL,
    minimum double precision,
    maximum double precision,
    CONSTRAINT pk_environmental_targets PRIMARY KEY (profile_version_id, measurement_type_id),
    CONSTRAINT fk_environmental_targets_version FOREIGN KEY (profile_version_id)
        REFERENCES preferences.profile_versions ON DELETE RESTRICT,
    CONSTRAINT fk_environmental_targets_type FOREIGN KEY (measurement_type_id)
        REFERENCES telemetry.measurement_types ON DELETE RESTRICT,
    CONSTRAINT chk_environmental_targets_range CHECK (
        (minimum IS NOT NULL OR maximum IS NOT NULL)
        AND (minimum IS NULL OR (minimum > '-Infinity' AND minimum < 'Infinity'))
        AND (maximum IS NULL OR (maximum > '-Infinity' AND maximum < 'Infinity'))
        AND (minimum IS NULL OR maximum IS NULL OR minimum < maximum)
    )
);

CREATE TABLE preferences.required_facilities (
    profile_version_id uuid NOT NULL,
    facility_id uuid NOT NULL,
    quantity integer NOT NULL DEFAULT 1,
    importance text NOT NULL DEFAULT 'required',
    CONSTRAINT pk_required_facilities PRIMARY KEY (profile_version_id, facility_id),
    CONSTRAINT fk_required_facilities_version FOREIGN KEY (profile_version_id)
        REFERENCES preferences.profile_versions ON DELETE RESTRICT,
    CONSTRAINT fk_required_facilities_facility FOREIGN KEY (facility_id)
        REFERENCES rooms.facilities ON DELETE RESTRICT,
    CONSTRAINT chk_required_facilities_quantity CHECK (quantity > 0),
    CONSTRAINT chk_required_facilities_importance CHECK (importance IN ('required', 'preferred'))
);

CREATE TABLE preferences.location_preferences (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    profile_version_id uuid NOT NULL,
    building_id uuid,
    location_text text,
    CONSTRAINT pk_location_preferences PRIMARY KEY (id),
    CONSTRAINT fk_location_preferences_version FOREIGN KEY (profile_version_id)
        REFERENCES preferences.profile_versions ON DELETE RESTRICT,
    CONSTRAINT fk_location_preferences_building FOREIGN KEY (building_id)
        REFERENCES rooms.buildings ON DELETE RESTRICT,
    CONSTRAINT chk_location_preferences_target CHECK (building_id IS NOT NULL OR coalesce(btrim(location_text), '') <> '')
);

CREATE INDEX idx_location_preferences_profile_version_id ON preferences.location_preferences (profile_version_id);

CREATE TABLE preferences.schedule_preferences (
    profile_version_id uuid NOT NULL,
    starts_at timestamptz,
    duration_minutes integer NOT NULL,
    setup_minutes integer NOT NULL DEFAULT 0,
    require_availability boolean NOT NULL DEFAULT true,
    CONSTRAINT pk_schedule_preferences PRIMARY KEY (profile_version_id),
    CONSTRAINT fk_schedule_preferences_version FOREIGN KEY (profile_version_id)
        REFERENCES preferences.profile_versions ON DELETE RESTRICT,
    CONSTRAINT chk_schedule_preferences_duration CHECK (duration_minutes BETWEEN 1 AND 1440),
    CONSTRAINT chk_schedule_preferences_setup CHECK (setup_minutes IN (0, 15, 30)
        AND (starts_at IS NOT NULL OR setup_minutes = 0))
);

CREATE TABLE preferences.ahp_criteria (
    profile_version_id uuid NOT NULL,
    measurement_type_id smallint NOT NULL,
    CONSTRAINT pk_ahp_criteria PRIMARY KEY (profile_version_id, measurement_type_id),
    CONSTRAINT fk_ahp_criteria_version FOREIGN KEY (profile_version_id)
        REFERENCES preferences.profile_versions ON DELETE RESTRICT,
    CONSTRAINT fk_ahp_criteria_type FOREIGN KEY (measurement_type_id)
        REFERENCES telemetry.measurement_types ON DELETE RESTRICT
);

CREATE TABLE preferences.ahp_comparisons (
    profile_version_id uuid NOT NULL,
    first_criterion_id smallint NOT NULL,
    second_criterion_id smallint NOT NULL,
    strength smallint NOT NULL,
    favor_second boolean NOT NULL DEFAULT false,
    CONSTRAINT pk_ahp_comparisons PRIMARY KEY (profile_version_id, first_criterion_id, second_criterion_id),
    CONSTRAINT fk_ahp_comparisons_first FOREIGN KEY (profile_version_id, first_criterion_id)
        REFERENCES preferences.ahp_criteria ON DELETE RESTRICT,
    CONSTRAINT fk_ahp_comparisons_second FOREIGN KEY (profile_version_id, second_criterion_id)
        REFERENCES preferences.ahp_criteria ON DELETE RESTRICT,
    CONSTRAINT chk_ahp_comparisons_order CHECK (first_criterion_id < second_criterion_id),
    CONSTRAINT chk_ahp_comparisons_scale CHECK (strength IN (1, 3, 5, 7, 9) AND (strength <> 1 OR NOT favor_second))
);

-- A draft and its children are editable until the publication update commits.
CREATE FUNCTION preferences.guard_publication() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF OLD.published_at IS NOT NULL THEN
        RAISE EXCEPTION 'Published versions are immutable' USING ERRCODE = '23514';
    END IF;
    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER guard_publication BEFORE UPDATE OR DELETE ON preferences.profile_versions
    FOR EACH ROW EXECUTE FUNCTION preferences.guard_publication();

CREATE FUNCTION preferences.guard_version_child() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    parent_id uuid;
BEGIN
    IF TG_OP = 'UPDATE' AND NEW.profile_version_id <> OLD.profile_version_id THEN
        RAISE EXCEPTION 'Cannot move version contents' USING ERRCODE = '23514';
    END IF;
    parent_id := CASE WHEN TG_OP = 'DELETE' THEN OLD.profile_version_id ELSE NEW.profile_version_id END;
    -- Serialize edits with publication, including inserts into previously empty collections.
    PERFORM 1 FROM preferences.profile_versions WHERE id = parent_id AND published_at IS NULL FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'An editable draft is required' USING ERRCODE = '23514';
    END IF;
    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER guard_version_child BEFORE INSERT OR UPDATE OR DELETE ON preferences.environmental_targets
    FOR EACH ROW EXECUTE FUNCTION preferences.guard_version_child();
CREATE TRIGGER guard_version_child BEFORE INSERT OR UPDATE OR DELETE ON preferences.required_facilities
    FOR EACH ROW EXECUTE FUNCTION preferences.guard_version_child();
CREATE TRIGGER guard_version_child BEFORE INSERT OR UPDATE OR DELETE ON preferences.location_preferences
    FOR EACH ROW EXECUTE FUNCTION preferences.guard_version_child();
CREATE TRIGGER guard_version_child BEFORE INSERT OR UPDATE OR DELETE ON preferences.schedule_preferences
    FOR EACH ROW EXECUTE FUNCTION preferences.guard_version_child();
CREATE TRIGGER guard_version_child BEFORE INSERT OR UPDATE OR DELETE ON preferences.ahp_criteria
    FOR EACH ROW EXECUTE FUNCTION preferences.guard_version_child();
CREATE TRIGGER guard_version_child BEFORE INSERT OR UPDATE OR DELETE ON preferences.ahp_comparisons
    FOR EACH ROW EXECUTE FUNCTION preferences.guard_version_child();
