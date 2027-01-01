-- Invalidation after a password or status change looks up all unclaimed links by owner.
CREATE INDEX idx_password_reset_outstanding_owner
    ON identity.password_reset_tokens (user_id) WHERE used_at IS NULL;
