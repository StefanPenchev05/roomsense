-- Operator-only, run once on a private connection after verifying the registrant.
-- The caller supplies roomsense.bootstrap_user on this database session.
DO $bootstrap$
DECLARE
    target uuid := current_setting('roomsense.bootstrap_user')::uuid;
BEGIN
    LOCK TABLE identity.users, identity.user_roles IN SHARE ROW EXCLUSIVE MODE;
    IF EXISTS (SELECT FROM identity.user_roles ur JOIN identity.roles r ON r.id=ur.role_id
               WHERE r.name='administrator') THEN
        RAISE EXCEPTION 'Administrator already provisioned';
    END IF;
    IF NOT EXISTS (SELECT FROM identity.users u WHERE u.id=target AND u.status='pending'
        AND (SELECT array_agg(r.name) FROM identity.user_roles ur JOIN identity.roles r ON r.id=ur.role_id
             WHERE ur.user_id=u.id) = ARRAY['viewer']::text[]) THEN
        RAISE EXCEPTION 'Expected a pending viewer';
    END IF;
    UPDATE identity.users SET status='active',updated_at=clock_timestamp() WHERE id=target;
    UPDATE identity.user_roles SET role_id=(SELECT id FROM identity.roles WHERE name='administrator'),
        assigned_at=clock_timestamp() WHERE user_id=target;
    DELETE FROM identity.password_reset_tokens WHERE user_id=target AND used_at IS NULL;
    UPDATE identity.sessions SET revoked_at=clock_timestamp() WHERE user_id=target AND revoked_at IS NULL;
    RAISE NOTICE 'Provisioned initial administrator %',target;
END
$bootstrap$;
