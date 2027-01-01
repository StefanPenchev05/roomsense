use super::repositories::fixture;
use anyhow::Result;
use roomsense_backend::{
    application::{AccessError, PersistenceError, Secret},
    domains::identity::{
        application::Revocation,
        domain::{Permission, Role},
    },
};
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
    assert!(digest.len() == 32 && digest != login.token.as_bytes());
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
