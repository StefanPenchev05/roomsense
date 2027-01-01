use super::repositories::fixture;
use anyhow::Result;
use roomsense_backend::{
    application::{AccessError, PersistenceError, Secret},
    domains::identity::{
        application::Revocation,
        domain::{Permission, Role},
    },
};
use sha2::{Digest, Sha256};
use sqlx::Executor;

const PASS: &str = "a synthetic test passphrase";
const EMAIL: &str = "new@example.test";
fn secret(s: &str) -> Secret {
    Secret::new(s.to_owned())
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn register_login_revocation_activity_and_cleanup() -> Result<()> {
    let (state, mut db) = fixture("sessions").await?;
    let auth = &state.services()?.identity;
    let (a, b) = tokio::join!(
        auth.register(
            " New@Example.test ".into(),
            "N".into(),
            "B".into(),
            secret(PASS)
        ),
        auth.register(EMAIL.into(), "N".into(), "B".into(), secret(PASS))
    );
    let user = match (a, b) {
        (Ok(u), Err(AccessError::Storage(PersistenceError::Conflict)))
        | (Err(AccessError::Storage(PersistenceError::Conflict)), Ok(u)) => u,
        _ => panic!("one registration should win"),
    };
    assert_eq!(user.email(), EMAIL);
    let login = auth.login(EMAIL, secret(PASS)).await?;
    let p = auth.authenticate(&login.token).await?;
    assert_eq!(p.current()?.roles, [Role::Viewer]);
    assert!(!p.allows(Permission::ManageUsers));
    let (hash, digest, last): (String, Vec<u8>, bool) = sqlx::query_as(
        "SELECT password_hash,token_hash,last_used_at IS NULL
        FROM identity.sessions s JOIN identity.users u ON u.id=s.user_id WHERE s.id=$1",
    )
    .bind(p.session_id())
    .fetch_one(&mut db)
    .await?;
    assert!(hash.starts_with("$argon2id$v=19$") && !hash.contains(PASS));
    assert!(digest.as_slice() == &Sha256::digest(login.token.as_bytes())[..]);
    assert!(last);
    db.execute("UPDATE identity.sessions SET created_at=now()-interval '6 minutes'")
        .await?;
    auth.authenticate(&login.token).await?;
    let second = auth.login(EMAIL, secret(PASS)).await?;
    let list = auth.sessions(&p).await?;
    assert_eq!(list.len(), 2);
    assert!(list[1].last_used_at.is_some());
    auth.revoke(&p, Revocation::Others).await?;
    assert!(matches!(
        auth.authenticate(&second.token).await,
        Err(AccessError::Unauthorized)
    ));
    auth.revoke(&p, Revocation::Selected(p.session_id()))
        .await?;
    assert!(auth.authenticate(&login.token).await.is_err());
    db.execute("UPDATE identity.sessions SET expires_at=now()")
        .await?;
    assert_eq!(auth.cleanup().await?, 2);
    state.close().await;
    Ok(())
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn recovery_is_atomic_even_across_different_links_and_late_failure() -> Result<()> {
    let (state, mut db) = fixture("recovery").await?;
    let services = state.services()?;
    let auth = &services.identity;
    let inbox = services.test_inbox.as_ref().unwrap();
    auth.register(EMAIL.into(), "N".into(), "B".into(), secret(PASS))
        .await?;
    let login = auth.login(EMAIL, secret(PASS)).await?;
    auth.forgot("absent@example.test").await?;
    assert!(inbox.take().is_none());
    let take = || {
        let (recipient, link) = inbox.take().unwrap();
        assert_eq!(recipient, EMAIL);
        secret(link.strip_prefix("https://example.test/reset#").unwrap())
    };
    auth.forgot(EMAIL).await?;
    let first = take();
    let digest: Vec<u8> =
        sqlx::query_scalar("SELECT token_hash FROM identity.password_reset_tokens")
            .fetch_one(&mut db)
            .await?;
    assert!(digest.as_slice() == &Sha256::digest(first.as_bytes())[..]);
    db.execute(
        "ALTER TABLE identity.sessions ADD CONSTRAINT force_rollback CHECK (revoked_at IS NULL)",
    )
    .await?;
    let password = "a replacement passphrase";
    assert!(matches!(
        auth.reset(first.clone(), secret(password)).await,
        Err(AccessError::Storage(_))
    ));
    assert!(auth.authenticate(&login.token).await.is_ok());
    db.execute("ALTER TABLE identity.sessions DROP CONSTRAINT force_rollback")
        .await?;
    auth.forgot(EMAIL).await?;
    let second = take();
    let (a, b) = tokio::join!(
        auth.reset(first.clone(), secret(password)),
        auth.reset(second.clone(), secret(password))
    );
    assert!(matches!(
        (a, b),
        (Ok(()), Err(AccessError::Invalid)) | (Err(AccessError::Invalid), Ok(()))
    ));
    assert_eq!(
        auth.reset(first, secret(PASS)).await,
        Err(AccessError::Invalid)
    );
    assert_eq!(
        auth.reset(second, secret(PASS)).await,
        Err(AccessError::Invalid)
    );
    assert!(auth.authenticate(&login.token).await.is_err());
    assert!(auth.login(EMAIL, secret(PASS)).await.is_err());
    auth.login(EMAIL, secret(password)).await?;
    state.close().await;
    Ok(())
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn device_rotation_checks_live_admin_grant_and_registry_state() -> Result<()> {
    let (state, mut db) = fixture("credentials").await?;
    let services = state.services()?;
    let auth = &services.identity;
    let devices = &services.devices;
    let device = sqlx::query_scalar("SELECT id FROM devices.devices")
        .fetch_one(&mut db)
        .await?;
    let user = auth
        .register(EMAIL.into(), "N".into(), "B".into(), secret(PASS))
        .await?;
    let login = auth.login(EMAIL, secret(PASS)).await?;
    let p = auth.authenticate(&login.token).await?;
    assert!(matches!(
        devices.issue(&p, device, None).await,
        Err(AccessError::Forbidden)
    ));
    sqlx::query("UPDATE identity.user_roles SET role_id=(SELECT id FROM identity.roles WHERE name='administrator') WHERE user_id=$1")
        .bind(user.id()).execute(&mut db).await?;
    let admin = auth.authenticate(&login.token).await?;
    let (_, old) = devices.issue(&admin, device, Some(300)).await?;
    assert!(
        devices
            .authenticate(&old)
            .await?
            .allows_telemetry("unit-01")
    );
    db.execute("UPDATE devices.device_credentials SET expires_at=now()")
        .await?;
    assert!(devices.authenticate(&old).await.is_err());
    let (_, old) = devices.issue(&admin, device, None).await?;
    let (current, token) = devices.issue(&admin, device, None).await?;
    let digest: Vec<u8> =
        sqlx::query_scalar("SELECT credential_hash FROM devices.device_credentials WHERE id=$1")
            .bind(current.id)
            .fetch_one(&mut db)
            .await?;
    assert!(digest.as_slice() == &Sha256::digest(token.as_bytes())[..]);
    assert!(current.expires_at.is_none());
    assert!(devices.authenticate(&old).await.is_err());
    assert!(devices.authenticate(&token).await.is_ok());
    assert_eq!(devices.list(&admin, device).await?.len(), 3);
    devices.revoke(&admin, device, current.id).await?;
    assert!(devices.authenticate(&token).await.is_err());
    let (_, token) = devices.issue(&admin, device, None).await?;
    devices.deactivate(&admin, device).await?;
    assert!(devices.authenticate(&token).await.is_err());
    assert!(devices.issue(&admin, device, None).await.is_err());
    db.execute("UPDATE devices.devices SET status='active',deactivated_at=NULL")
        .await?;
    db.execute("DELETE FROM identity.user_roles").await?;
    assert!(devices.issue(&admin, device, None).await.is_err());
    state.close().await;
    Ok(())
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn production_policy_has_no_capture_or_public_elevation_and_bootstraps_once() -> Result<()> {
    use roomsense_backend::{
        config::AppConfig, domains::identity::domain::Status, state::AppState,
    };
    use tokio_util::sync::CancellationToken;
    let (mut db, _) = super::fresh_database("bootstrap").await?;
    let cfg = AppConfig::from_values(
        "RoomSense",
        "production",
        "127.0.0.1",
        "5000",
        "info",
        "pretty",
    )?
    .with_database(super::runtime::config("bootstrap", 4)?);
    let state = AppState::new(cfg.into(), CancellationToken::new())?;
    let services = state.services()?;
    assert!(services.test_inbox.is_none());
    let auth = &services.identity;
    let pending = auth
        .register(EMAIL.into(), "N".into(), "B".into(), secret(PASS))
        .await?;
    assert_eq!(*pending.status(), Status::Pending);
    assert!(matches!(
        auth.login(EMAIL, secret(PASS)).await,
        Err(AccessError::Unauthorized)
    ));
    const SCRIPT: &str = include_str!("../../ops/bootstrap-administrator.sql");
    sqlx::query("SELECT set_config('roomsense.bootstrap_user',$1,false)")
        .bind(pending.id().to_string())
        .execute(&mut db)
        .await?;
    db.execute(SCRIPT).await?;
    assert!(db.execute(SCRIPT).await.is_err());
    let login = auth.login(EMAIL, secret(PASS)).await?;
    assert!(
        auth.authenticate(&login.token)
            .await?
            .allows(Permission::ManageRoles)
    );
    for email in [EMAIL, "absent@example.test"] {
        assert_eq!(auth.forgot(email).await, Err(AccessError::Unavailable));
    }
    state.close().await;
    Ok(())
}
