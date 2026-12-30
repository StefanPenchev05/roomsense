use super::{fresh_database, runtime::config};
use anyhow::Result;
use chrono::{DateTime, Utc};
use roomsense_backend::{
    application::PersistenceError,
    config::AppConfig,
    domains::{identity::domain::Status, preferences::domain::Selection},
    state::AppState,
};
use sqlx::{Executor, PgConnection};
use std::sync::Arc;
use tokio_util::sync::CancellationToken;
use uuid::Uuid;

pub(super) async fn fixture(name: &str) -> Result<(AppState, PgConnection)> {
    let (mut admin, _) = fresh_database(name).await?;
    admin.execute(include_str!("fixtures.sql")).await?;
    let cfg = AppConfig::from_values("RoomSense", "test", "127.0.0.1", "5000", "info", "pretty")?
        .with_database(config(name, 4)?);
    let state = AppState::new(Arc::new(cfg), CancellationToken::new())?;
    state.ready().await?;
    Ok((state, admin))
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn account_reconstruction_registration_rollback_and_single_reset_claim() -> Result<()> {
    let (state, mut db) = fixture("accounts").await?;
    let users = &state.services()?.accounts;
    let email = "New@example.test";
    assert_eq!(
        users
            .register(email, "N", "One", "fake".into(), "missing")
            .await,
        Err(PersistenceError::InvalidReference)
    );
    assert!(users.find(email).await?.is_none());
    let user = users
        .register(email, "N", "One", "fake".into(), "viewer")
        .await?;
    assert_eq!(user.status(), &Status::Pending);
    assert_eq!(users.find("new@EXAMPLE.test").await?.as_ref(), Some(&user));
    assert_eq!(
        users
            .register("new@example.test", "N", "One", "fake".into(), "viewer")
            .await,
        Err(PersistenceError::Conflict)
    );
    sqlx::query(
        "INSERT INTO identity.password_reset_tokens (user_id,token_hash,expires_at)
        VALUES ($1,'digest',now()+interval '1 hour')",
    )
    .bind(user.id())
    .execute(&mut db)
    .await?;
    sqlx::query(
        "INSERT INTO identity.sessions (user_id,token_hash,expires_at)
        VALUES ($1,'session',now()+interval '1 hour')",
    )
    .bind(user.id())
    .execute(&mut db)
    .await?;
    let (a, b) = tokio::join!(
        users.reset_password(b"digest", "first".into()),
        users.reset_password(b"digest", "second".into())
    );
    let winner = match (a, b) {
        (Ok(id), Err(PersistenceError::NotFound)) if id == user.id() => "first",
        (Err(PersistenceError::NotFound), Ok(id)) if id == user.id() => "second",
        _ => panic!("exactly one reset must succeed"),
    };
    let stored:(String,bool,i64) = sqlx::query_as(
        "SELECT u.password_hash,s.revoked_at IS NOT NULL,(SELECT count(*) FROM identity.user_roles WHERE user_id=u.id)
         FROM identity.users u JOIN identity.sessions s ON u.id=s.user_id WHERE u.id=$1"
    ).bind(user.id()).fetch_one(&mut db).await?;
    assert_eq!(stored, (winner.into(), true, 1));
    state.close().await;
    Ok(())
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn reassign_rolls_back_invalid_destination_and_rejects_stale_moves() -> Result<()> {
    let (state, mut db) = fixture("moves").await?;
    let moves = &state.services()?.placements;
    let (device,assignment,room): (Uuid,Uuid,Uuid) = sqlx::query_as(
        "SELECT device_id,id,(SELECT id FROM rooms.rooms WHERE code='B') FROM devices.device_assignments"
    ).fetch_one(&mut db).await?;
    let at = "2024-01-03T00:00:00Z".parse::<DateTime<Utc>>()?;
    assert_eq!(
        moves.reassign(device, assignment, Uuid::nil(), at).await,
        Err(PersistenceError::InvalidReference)
    );
    let (a, b) = tokio::join!(
        moves.reassign(device, assignment, room, at),
        moves.reassign(device, assignment, room, at)
    );
    let updated = match (a, b) {
        (Ok(next), Err(PersistenceError::Conflict))
        | (Err(PersistenceError::Conflict), Ok(next)) => next,
        _ => panic!("one move must win"),
    };
    assert_eq!(updated.room(), room);
    let count: i64 = sqlx::query_scalar("SELECT count(*) FROM devices.device_assignments")
        .fetch_one(&mut db)
        .await?;
    assert_eq!(count, 2);
    state.close().await;
    Ok(())
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn selection_is_owner_scoped_and_rename_conflicts_restore_flags() -> Result<()> {
    let (state, mut db) = fixture("profiles").await?;
    let profiles = &state.services()?.profiles;
    let owner: Uuid = sqlx::query_scalar("SELECT id FROM identity.users WHERE first_name='Ada'")
        .fetch_one(&mut db)
        .await?;
    let first: Uuid = sqlx::query_scalar(
        "INSERT INTO preferences.profiles(user_id,name,is_active,is_default)
        VALUES ($1,'One',true,true) RETURNING id",
    )
    .bind(owner)
    .fetch_one(&mut db)
    .await?;
    let second: Uuid = sqlx::query_scalar(
        "INSERT INTO preferences.profiles(user_id,name)
        VALUES ($1,'Two') RETURNING id",
    )
    .bind(owner)
    .fetch_one(&mut db)
    .await?;
    assert_eq!(
        profiles
            .edit(Uuid::nil(), second, None, Selection::Both)
            .await,
        Err(PersistenceError::NotFound)
    );
    assert_eq!(
        profiles
            .edit(owner, second, Some("one".into()), Selection::Both)
            .await,
        Err(PersistenceError::Conflict)
    );
    let current: Uuid =
        sqlx::query_scalar("SELECT id FROM preferences.profiles WHERE is_active AND is_default")
            .fetch_one(&mut db)
            .await?;
    assert_eq!(current, first);
    profiles
        .edit(owner, second, Some("Lab".into()), Selection::Active)
        .await?;
    let selected: (String, bool) =
        sqlx::query_as("SELECT name,is_default FROM preferences.profiles WHERE is_active")
            .fetch_one(&mut db)
            .await?;
    assert_eq!(selected, ("Lab".into(), false));
    let (a, b) = tokio::join!(
        profiles.edit(owner, first, None, Selection::Both),
        profiles.edit(owner, second, None, Selection::Both)
    );
    a?;
    b?;
    let count: i64 = sqlx::query_scalar(
        "SELECT count(*) FROM preferences.profiles WHERE is_active AND is_default",
    )
    .fetch_one(&mut db)
    .await?;
    assert_eq!(count, 1);
    state.close().await;
    Ok(())
}
