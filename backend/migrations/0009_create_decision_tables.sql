CREATE TABLE decision.comfort_profiles (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    name text NOT NULL,
    CONSTRAINT pk_comfort_profiles PRIMARY KEY (id),
    CONSTRAINT uq_comfort_profiles_name UNIQUE (name),
    CONSTRAINT chk_comfort_profiles_name CHECK (btrim(name) <> '')
);

CREATE TABLE decision.comfort_profile_versions (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    comfort_profile_id uuid NOT NULL,
    version integer NOT NULL,
    published_at timestamptz,
    CONSTRAINT pk_comfort_profile_versions PRIMARY KEY (id),
    CONSTRAINT fk_comfort_profile_versions_profile FOREIGN KEY (comfort_profile_id)
        REFERENCES decision.comfort_profiles ON DELETE RESTRICT,
    CONSTRAINT uq_comfort_profile_versions_comfort_profile_id_version UNIQUE (comfort_profile_id, version),
    CONSTRAINT chk_comfort_profile_versions_version CHECK (version > 0)
);

CREATE TABLE decision.comfort_profile_criteria (
    comfort_profile_version_id uuid NOT NULL,
    measurement_type_id smallint NOT NULL,
    curve jsonb NOT NULL,
    CONSTRAINT pk_comfort_profile_criteria PRIMARY KEY (comfort_profile_version_id, measurement_type_id),
    CONSTRAINT fk_comfort_profile_criteria_version FOREIGN KEY (comfort_profile_version_id)
        REFERENCES decision.comfort_profile_versions ON DELETE RESTRICT,
    CONSTRAINT fk_comfort_profile_criteria_type FOREIGN KEY (measurement_type_id)
        REFERENCES telemetry.measurement_types ON DELETE RESTRICT,
    CONSTRAINT chk_comfort_profile_criteria_curve CHECK (jsonb_typeof(curve) = 'object' AND curve <> '{}')
);

CREATE TRIGGER guard_publication BEFORE UPDATE OR DELETE ON decision.comfort_profile_versions
    FOR EACH ROW EXECUTE FUNCTION preferences.guard_publication();

CREATE FUNCTION decision.guard_comfort_criterion() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    parent_id uuid;
BEGIN
    IF TG_OP = 'UPDATE' AND NEW.comfort_profile_version_id <> OLD.comfort_profile_version_id THEN
        RAISE EXCEPTION 'Cannot move a comfort criterion' USING ERRCODE = '23514';
    END IF;
    parent_id := CASE WHEN TG_OP = 'DELETE' THEN OLD.comfort_profile_version_id ELSE NEW.comfort_profile_version_id END;
    PERFORM 1 FROM decision.comfort_profile_versions WHERE id = parent_id AND published_at IS NULL FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'An editable comfort draft is required' USING ERRCODE = '23514';
    END IF;
    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER guard_comfort_criterion BEFORE INSERT OR UPDATE OR DELETE ON decision.comfort_profile_criteria
    FOR EACH ROW EXECUTE FUNCTION decision.guard_comfort_criterion();

-- Independently published mandatory policy, outside teacher control.
CREATE TABLE decision.safety_rule_versions (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    version integer NOT NULL,
    rules jsonb NOT NULL,
    published_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT pk_safety_rule_versions PRIMARY KEY (id),
    CONSTRAINT uq_safety_rule_versions_version UNIQUE (version),
    CONSTRAINT chk_safety_rule_versions_version CHECK (version > 0),
    CONSTRAINT chk_safety_rule_versions_rules CHECK (jsonb_typeof(rules) = 'object' AND rules <> '{}')
);

-- Insert a terminal result and its evidence in one transaction.
CREATE TABLE decision.recommendation_runs (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    user_id uuid NOT NULL,
    profile_version_id uuid NOT NULL,
    comfort_profile_version_id uuid NOT NULL,
    safety_rule_version_id uuid NOT NULL,
    algorithm_version text NOT NULL,
    evaluated_at timestamptz NOT NULL,
    status text NOT NULL,
    duration_ms integer NOT NULL,
    consistency_ratio double precision,
    CONSTRAINT pk_recommendation_runs PRIMARY KEY (id),
    CONSTRAINT fk_recommendation_runs_profile_owner FOREIGN KEY (profile_version_id, user_id)
        REFERENCES preferences.profile_versions (id, user_id) ON DELETE RESTRICT,
    CONSTRAINT fk_recommendation_runs_comfort FOREIGN KEY (comfort_profile_version_id)
        REFERENCES decision.comfort_profile_versions ON DELETE RESTRICT,
    CONSTRAINT fk_recommendation_runs_safety FOREIGN KEY (safety_rule_version_id)
        REFERENCES decision.safety_rule_versions ON DELETE RESTRICT,
    CONSTRAINT chk_recommendation_runs_algorithm CHECK (btrim(algorithm_version) <> ''),
    CONSTRAINT chk_recommendation_runs_status CHECK (status IN ('completed', 'failed')),
    CONSTRAINT chk_recommendation_runs_duration CHECK (duration_ms >= 0),
    CONSTRAINT chk_recommendation_runs_ratio CHECK (consistency_ratio >= 0 AND consistency_ratio < 'Infinity')
);

CREATE INDEX idx_recommendation_runs_user_id_evaluated_at
    ON decision.recommendation_runs (user_id, evaluated_at DESC);

CREATE FUNCTION decision.require_published_versions() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM preferences.profile_versions WHERE id = NEW.profile_version_id AND published_at IS NULL)
        OR EXISTS (SELECT 1 FROM decision.comfort_profile_versions
                   WHERE id = NEW.comfort_profile_version_id AND published_at IS NULL)
    THEN
        RAISE EXCEPTION 'Recommendation inputs must be published' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER require_published_versions AFTER INSERT ON decision.recommendation_runs
    FOR EACH ROW EXECUTE FUNCTION decision.require_published_versions();

CREATE TABLE decision.recommendation_room_scores (
    run_id uuid NOT NULL,
    room_id uuid NOT NULL,
    eligible boolean NOT NULL,
    exclusion_reasons text[] NOT NULL DEFAULT '{}',
    rank integer,
    score double precision,
    CONSTRAINT pk_recommendation_room_scores PRIMARY KEY (run_id, room_id),
    CONSTRAINT fk_recommendation_room_scores_run FOREIGN KEY (run_id)
        REFERENCES decision.recommendation_runs ON DELETE RESTRICT,
    CONSTRAINT fk_recommendation_room_scores_room FOREIGN KEY (room_id)
        REFERENCES rooms.rooms ON DELETE RESTRICT,
    CONSTRAINT chk_recommendation_room_scores_result CHECK (
        (eligible AND cardinality(exclusion_reasons) = 0 AND rank IS NOT NULL AND rank > 0 AND score IS NOT NULL)
        OR (NOT eligible AND cardinality(exclusion_reasons) > 0 AND rank IS NULL AND score IS NULL)
    ),
    CONSTRAINT chk_recommendation_room_scores_score CHECK (score BETWEEN 0 AND 1)
);

CREATE UNIQUE INDEX uq_recommendation_room_scores_run_id_rank
    ON decision.recommendation_room_scores (run_id, rank) WHERE eligible;

CREATE TABLE decision.recommendation_criterion_results (
    run_id uuid NOT NULL,
    room_id uuid NOT NULL,
    measurement_type_id smallint NOT NULL,
    weight double precision NOT NULL,
    compliance double precision NOT NULL,
    contribution double precision NOT NULL,
    CONSTRAINT pk_recommendation_criterion_results PRIMARY KEY (run_id, room_id, measurement_type_id),
    CONSTRAINT fk_recommendation_criterion_results_score FOREIGN KEY (run_id, room_id)
        REFERENCES decision.recommendation_room_scores ON DELETE RESTRICT,
    CONSTRAINT fk_recommendation_criterion_results_type FOREIGN KEY (measurement_type_id)
        REFERENCES telemetry.measurement_types ON DELETE RESTRICT,
    CONSTRAINT chk_recommendation_criterion_results_weight CHECK (weight BETWEEN 0 AND 1),
    CONSTRAINT chk_recommendation_criterion_results_compliance CHECK (compliance BETWEEN 0 AND 1),
    CONSTRAINT chk_recommendation_criterion_results_contribution CHECK (contribution BETWEEN 0 AND 1)
);

CREATE TABLE decision.recommendation_input_snapshots (
    run_id uuid NOT NULL,
    schema_version integer NOT NULL,
    inputs jsonb NOT NULL,
    CONSTRAINT pk_recommendation_input_snapshots PRIMARY KEY (run_id),
    CONSTRAINT fk_recommendation_input_snapshots_run FOREIGN KEY (run_id)
        REFERENCES decision.recommendation_runs ON DELETE RESTRICT,
    CONSTRAINT chk_recommendation_input_snapshots_version CHECK (schema_version > 0),
    CONSTRAINT chk_recommendation_input_snapshots_inputs CHECK (
        jsonb_typeof(inputs) = 'object' AND inputs ?& ARRAY['rooms', 'measurements', 'availability']
        AND jsonb_typeof(inputs->'rooms') = 'array'
        AND jsonb_typeof(inputs->'measurements') = 'array'
        AND jsonb_typeof(inputs->'availability') = 'array'
    )
);

CREATE FUNCTION decision.reject_revision() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION '% records are immutable', TG_TABLE_NAME USING ERRCODE = '23514';
END;
$$;

CREATE TRIGGER reject_revision BEFORE UPDATE OR DELETE ON decision.safety_rule_versions
    FOR EACH ROW EXECUTE FUNCTION decision.reject_revision();
CREATE TRIGGER reject_revision BEFORE UPDATE OR DELETE ON decision.recommendation_runs
    FOR EACH ROW EXECUTE FUNCTION decision.reject_revision();
CREATE TRIGGER reject_revision BEFORE UPDATE OR DELETE ON decision.recommendation_room_scores
    FOR EACH ROW EXECUTE FUNCTION decision.reject_revision();
CREATE TRIGGER reject_revision BEFORE UPDATE OR DELETE ON decision.recommendation_criterion_results
    FOR EACH ROW EXECUTE FUNCTION decision.reject_revision();
CREATE TRIGGER reject_revision BEFORE UPDATE OR DELETE ON decision.recommendation_input_snapshots
    FOR EACH ROW EXECUTE FUNCTION decision.reject_revision();
