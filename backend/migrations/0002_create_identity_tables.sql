CREATE TABLE identity.users (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    email text NOT NULL,
    password_hash text NOT NULL,
    first_name text NOT NULL,
    last_name text NOT NULL,
    status text NOT NULL DEFAULT 'pending',
    email_verified_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT pk_users PRIMARY KEY (id),
    CONSTRAINT chk_users_email CHECK (email <> '' AND email !~ '[[:space:]]'),
    CONSTRAINT chk_users_hash CHECK (btrim(password_hash) <> ''),
    CONSTRAINT chk_users_names CHECK (btrim(first_name) <> '' AND btrim(last_name) <> ''),
    CONSTRAINT chk_users_status CHECK (status IN ('pending', 'active', 'disabled')),
    CONSTRAINT chk_users_updated CHECK (updated_at >= created_at)
);

-- Preserve display spelling. Apply the same lower() expression on lookup.
CREATE UNIQUE INDEX uq_users_email ON identity.users (lower(email));

CREATE TABLE identity.roles (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    name text NOT NULL,
    description text NOT NULL,
    CONSTRAINT pk_roles PRIMARY KEY (id),
    CONSTRAINT uq_roles_name UNIQUE (name),
    CONSTRAINT chk_roles_name CHECK (btrim(name) <> '')
);

-- Stable AppRole keys from desktop/lib/features/users/domain/access.dart.
INSERT INTO identity.roles (name, description) VALUES
    ('administrator', 'Manage the workspace, accounts and system settings'),
    ('operator', 'Monitor the building and manage operations'),
    ('viewer', 'View environmental data and manage personal preferences');

CREATE TABLE identity.user_roles (
    user_id uuid NOT NULL,
    role_id uuid NOT NULL,
    assigned_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT pk_user_roles PRIMARY KEY (user_id, role_id),
    CONSTRAINT fk_user_roles_user FOREIGN KEY (user_id) REFERENCES identity.users ON DELETE CASCADE,
    CONSTRAINT fk_user_roles_role FOREIGN KEY (role_id) REFERENCES identity.roles ON DELETE RESTRICT
);

CREATE INDEX idx_user_roles_role_id_user_id ON identity.user_roles (role_id, user_id);

CREATE TABLE identity.sessions (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    user_id uuid NOT NULL,
    token_hash bytea NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    expires_at timestamptz NOT NULL,
    revoked_at timestamptz,
    last_used_at timestamptz,
    CONSTRAINT pk_sessions PRIMARY KEY (id),
    CONSTRAINT fk_sessions_user FOREIGN KEY (user_id) REFERENCES identity.users ON DELETE CASCADE,
    CONSTRAINT uq_sessions_token_hash UNIQUE (token_hash),
    CONSTRAINT chk_sessions_digest CHECK (octet_length(token_hash) > 0),
    CONSTRAINT chk_sessions_expiry CHECK (isfinite(expires_at) AND expires_at > created_at),
    CONSTRAINT chk_sessions_revocation CHECK (revoked_at >= created_at),
    CONSTRAINT chk_sessions_usage CHECK (last_used_at >= created_at AND last_used_at < expires_at)
);

CREATE INDEX idx_sessions_user_id ON identity.sessions (user_id);
CREATE INDEX idx_sessions_expires_at ON identity.sessions (expires_at);

CREATE TABLE identity.password_reset_tokens (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    user_id uuid NOT NULL,
    token_hash bytea NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    expires_at timestamptz NOT NULL,
    used_at timestamptz,
    CONSTRAINT pk_password_reset_tokens PRIMARY KEY (id),
    CONSTRAINT fk_password_reset_tokens_user FOREIGN KEY (user_id) REFERENCES identity.users ON DELETE CASCADE,
    CONSTRAINT uq_password_reset_tokens_token_hash UNIQUE (token_hash),
    CONSTRAINT chk_password_reset_tokens_digest CHECK (octet_length(token_hash) > 0),
    CONSTRAINT chk_password_reset_tokens_expiry CHECK (isfinite(expires_at) AND expires_at > created_at),
    CONSTRAINT chk_password_reset_tokens_usage CHECK (used_at >= created_at AND used_at < expires_at)
);

CREATE INDEX idx_password_reset_tokens_expires_at ON identity.password_reset_tokens (expires_at);
