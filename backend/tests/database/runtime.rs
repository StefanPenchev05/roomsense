use super::fresh_database;
use anyhow::Result;
use axum::{
    body::Body,
    http::{Request, StatusCode},
};
use roomsense_backend::{
    app::build_router,
    application::PersistenceError,
    config::{AppConfig, DatabaseConfig, Environment},
    infrastructure::database::Database,
    state::AppState,
};
use sqlx::Executor;
use std::{env, sync::Arc, time::Duration};
use tokio_util::sync::CancellationToken;
use tower::ServiceExt;

pub(super) fn config(name: &str, max: u32) -> Result<DatabaseConfig> {
    let port: u16 = env::var("ROOMSENSE_TEST_PORT")?.parse()?;
    let password = env::var("ROOMSENSE_TEST_PASSWORD")?;
    let url = format!("postgres://postgres:{password}@127.0.0.1:{port}/roomsense_test_{name}");
    Ok(DatabaseConfig::from_lookup(Environment::Test, |key| {
        Ok(match key {
            "ROOMSENSE_DATABASE_URL" => Some(url.clone()),
            "ROOMSENSE_DATABASE_MAX_CONNECTIONS" => Some(max.to_string()),
            "ROOMSENSE_DATABASE_ACQUIRE_TIMEOUT_MS" => Some("750".into()),
            _ => None,
        })
    })?
    .unwrap())
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn bounded_pool_recovers_after_exhaustion_and_connection_loss() -> Result<()> {
    let (mut admin, _) = fresh_database("pool").await?;
    let db = Database::open(&config("pool", 1)?)?;
    db.check().await?;
    let mut held = db.pool().acquire().await?;
    let pid: i32 = sqlx::query_scalar("SELECT pg_backend_pid()")
        .fetch_one(&mut *held)
        .await?;
    assert_eq!(db.metrics().connections, 1);
    assert_eq!(
        tokio::time::timeout(Duration::from_secs(3), db.check()).await?,
        Err(PersistenceError::Unavailable)
    );
    drop(held);
    sqlx::query("SELECT pg_terminate_backend($1, 2000)")
        .bind(pid)
        .execute(&mut admin)
        .await?;
    db.check().await?;
    let replaced: i32 = sqlx::query_scalar("SELECT pg_backend_pid()")
        .fetch_one(db.pool())
        .await?;
    assert_ne!(pid, replaced);
    assert_eq!(db.metrics().failed_probes, 1);
    db.close().await;
    assert!(db.pool().is_closed());
    assert_eq!(db.check().await, Err(PersistenceError::Unavailable));
    Ok(())
}

async fn get(app: &axum::Router, uri: &str) -> StatusCode {
    app.clone()
        .oneshot(Request::builder().uri(uri).body(Body::empty()).unwrap())
        .await
        .unwrap()
        .status()
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn readiness_checks_live_schema_without_modifying_history() -> Result<()> {
    let (mut admin, _) = fresh_database("health").await?;
    let config =
        AppConfig::from_values("RoomSense", "test", "127.0.0.1", "5000", "info", "pretty")?
            .with_database(config("health", 2)?);
    let cancel = CancellationToken::new();
    let state = AppState::new(Arc::new(config), cancel.clone())?;
    let app = build_router(state.clone());
    let ready = "/api/v1/health/ready";
    assert_eq!(get(&app, ready).await, StatusCode::OK);
    admin
        .execute("ALTER TABLE public._sqlx_migrations RENAME TO saved_history")
        .await?;
    assert_eq!(get(&app, ready).await, StatusCode::SERVICE_UNAVAILABLE);
    assert_eq!(get(&app, "/api/v1/health/live").await, StatusCode::OK);
    admin
        .execute("ALTER TABLE public.saved_history RENAME TO _sqlx_migrations")
        .await?;
    assert_eq!(get(&app, ready).await, StatusCode::OK);
    for change in [
        "UPDATE public._sqlx_migrations SET checksum='wrong' WHERE version=1",
        "UPDATE public._sqlx_migrations SET success=false WHERE version=1",
        "DELETE FROM public._sqlx_migrations WHERE version=1",
        "UPDATE public._sqlx_migrations SET version=9999 WHERE version=1",
        "ALTER TABLE rooms.rooms RENAME TO missing_rooms",
    ] {
        admin
            .execute("CREATE TEMP TABLE saved AS TABLE public._sqlx_migrations")
            .await?;
        admin.execute(change).await?;
        assert_eq!(
            state.ready().await,
            Err(PersistenceError::Incompatible),
            "{change}"
        );
        if change.starts_with("ALTER") {
            admin
                .execute("ALTER TABLE rooms.missing_rooms RENAME TO rooms")
                .await?;
        } else {
            admin.execute("DELETE FROM public._sqlx_migrations; INSERT INTO public._sqlx_migrations SELECT * FROM saved").await?;
        }
        admin.execute("DROP TABLE saved").await?;
        state.ready().await?;
    }
    cancel.cancel();
    assert_eq!(get(&app, ready).await, StatusCode::SERVICE_UNAVAILABLE);
    state.close().await;
    Ok(())
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn readiness_rejects_column_drift_and_misnamed_partition_bounds() -> Result<()> {
    let (mut admin, _) = fresh_database("drift").await?;
    let db = Database::open(&config("drift", 1)?)?;
    db.check().await?;
    admin
        .execute("ALTER TABLE rooms.rooms RENAME COLUMN capacity TO seats")
        .await?;
    assert_eq!(db.check().await, Err(PersistenceError::Incompatible));
    admin
        .execute("ALTER TABLE rooms.rooms RENAME COLUMN seats TO capacity")
        .await?;
    db.check().await?;

    // Keep the expected name and attachment, but point it at next week's range.
    admin.execute(
        "DO $$
         DECLARE
             monday date := date_trunc('week', now() AT TIME ZONE 'UTC')::date;
             this_week text := 'measurements_' || to_char(monday, 'YYYYMMDD');
             next_week text := 'measurements_' || to_char(monday + 7, 'YYYYMMDD');
         BEGIN
             EXECUTE format('ALTER TABLE telemetry.measurements DETACH PARTITION telemetry.%I', this_week);
             EXECUTE format('ALTER TABLE telemetry.%I RENAME TO detached_week', this_week);
             EXECUTE format('ALTER TABLE telemetry.%I RENAME TO %I', next_week, this_week);
         END $$",
    ).await?;
    assert_eq!(db.check().await, Err(PersistenceError::Incompatible));
    db.close().await;
    Ok(())
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn liveness_survives_missing_database_and_readiness_recovers_without_restart() -> Result<()> {
    let cfg = AppConfig::from_values("RoomSense", "test", "127.0.0.1", "5000", "info", "pretty")?
        .with_database(config("delayed_start", 2)?);
    let state = AppState::new(Arc::new(cfg), CancellationToken::new())?;
    let app = build_router(state.clone());
    let ready = "/api/v1/health/ready";
    let live = "/api/v1/health/live";
    assert!(state.ready().await.is_err());
    assert_eq!(get(&app, live).await, StatusCode::OK);
    let response = app
        .clone()
        .oneshot(Request::builder().uri(ready).body(Body::empty())?)
        .await?;
    assert_eq!(response.status(), StatusCode::SERVICE_UNAVAILABLE);
    let bytes = axum::body::to_bytes(response.into_body(), 1024).await?;
    let body = std::str::from_utf8(&bytes)?;
    assert!(!body.contains(&env::var("ROOMSENSE_TEST_PASSWORD")?));
    assert!(!body.contains("delayed_start"));
    let (_admin, _) = fresh_database("delayed_start").await?;
    assert_eq!(get(&app, ready).await, StatusCode::OK);
    state.close().await;
    assert_eq!(get(&app, ready).await, StatusCode::SERVICE_UNAVAILABLE);
    assert_eq!(get(&app, live).await, StatusCode::OK);
    Ok(())
}
