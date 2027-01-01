use std::{env, path::Path};

use anyhow::{Context, Result};
use sqlx::{Connection, Executor, PgConnection, migrate::Migrator, postgres::PgConnectOptions};

async fn fresh_database(name: &str) -> Result<(PgConnection, Migrator)> {
    fresh_through(name, i64::MAX).await
}

async fn fresh_through(name: &str, through: i64) -> Result<(PgConnection, Migrator)> {
    // Only the disposable container started by tests/database/run.sh supplies these settings.
    let options = PgConnectOptions::new()
        .host("127.0.0.1")
        .port(env::var("ROOMSENSE_TEST_PORT")?.parse()?)
        .username("postgres")
        .password(&env::var("ROOMSENSE_TEST_PASSWORD")?)
        .database("postgres");
    let mut admin = PgConnection::connect_with(&options).await?;
    let version: String = sqlx::query_scalar("SHOW server_version_num")
        .fetch_one(&mut admin)
        .await?;
    assert_eq!(version.parse::<u32>()? / 10000, 17);

    // All names are test constants. Never reuse or drop an existing database.
    let database = format!("roomsense_test_{name}");
    admin
        .execute(format!("CREATE DATABASE {database} TEMPLATE template0").as_str())
        .await?;
    admin.close().await?;
    let mut db = PgConnection::connect_with(&options.database(&database)).await?;
    let mut migrations = Migrator::new(Path::new("./migrations")).await?;
    migrations
        .migrations
        .to_mut()
        .retain(|m| m.version <= through);
    migrations.run(&mut db).await?;
    db.execute(include_str!("database/helpers.sql")).await?;
    Ok((db, migrations))
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn migrations_are_repeatable_and_complete() -> Result<()> {
    let (mut db, migrations) = fresh_database("catalog").await?;
    let history = "SELECT version, checksum, installed_on::text, xmin::text FROM public._sqlx_migrations WHERE success ORDER BY version";
    let before = sqlx::query_as::<_, (i64, Vec<u8>, String, String)>(history)
        .fetch_all(&mut db)
        .await?;
    assert_eq!(before.len(), migrations.iter().count());
    migrations.run(&mut db).await?;
    let after = sqlx::query_as::<_, (i64, Vec<u8>, String, String)>(history)
        .fetch_all(&mut db)
        .await?;
    assert_eq!(before, after);
    db.execute(include_str!("database/catalog.sql")).await?;
    Ok(())
}

async fn scenario(name: &str, sql: &str) -> Result<()> {
    let (mut db, _) = fresh_database(name).await?;
    db.execute(include_str!("database/fixtures.sql"))
        .await
        .context("fixtures")?;
    db.execute(sql)
        .await
        .with_context(|| format!("{name} scenario"))?;
    Ok(())
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn accounts_inventory_and_assignments() -> Result<()> {
    scenario("registry", include_str!("database/registry.sql")).await
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn telemetry_provenance_partitioning_and_retention() -> Result<()> {
    let (mut db, _) = fresh_database("telemetry").await?;
    db.execute(include_str!("database/fixtures.sql")).await?;
    db.execute(include_str!("database/ingest.sql")).await?;
    db.execute(include_str!("database/telemetry.sql")).await?;
    Ok(())
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn version_ownership_publication_and_recommendations() -> Result<()> {
    scenario("decisions", include_str!("database/decisions.sql")).await
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn alert_lifecycle_and_calendar_overlap() -> Result<()> {
    scenario("events", include_str!("database/events.sql")).await
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn failed_ingestion_rolls_back_the_whole_transaction() -> Result<()> {
    let (mut db, _) = fresh_database("rollback").await?;
    db.execute(include_str!("database/fixtures.sql")).await?;
    let mut tx = db.begin().await?;
    tx.execute(include_str!("database/ingest.sql")).await?;
    let failure = tx.execute("INSERT INTO telemetry.measurements
        (device_id, room_id, message_id, measured_at, received_at, measurement_type_id, quality, value)
        SELECT device_id, room_id, message_id, measured_at, received_at, 2, 'valid', 'NaN'
        FROM telemetry.ingested_messages").await.unwrap_err();
    assert_eq!(
        failure.as_database_error().unwrap().code().as_deref(),
        Some("23514")
    );
    tx.rollback().await?;
    db.execute(
        "SELECT pg_temp.verify(
        NOT EXISTS (SELECT FROM telemetry.ingested_messages)
        AND NOT EXISTS (SELECT FROM telemetry.measurements)
        AND NOT EXISTS (SELECT FROM telemetry.latest_measurements), 'partial ingestion')",
    )
    .await?;
    Ok(())
}

#[path = "database/runtime.rs"]
mod runtime;

#[path = "database/repositories.rs"]
mod repositories;

#[path = "database/telemetry.rs"]
mod telemetry;

#[path = "database/decision.rs"]
mod decision;

#[path = "database/read_models.rs"]
mod read_models;

#[path = "database/isolation.rs"]
mod isolation;

#[path = "database/identity.rs"]
mod identity;

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn upgrade_from_persistence_keeps_existing_recovery_records() -> Result<()> {
    let (mut db, _) = fresh_through("upgrade", 13).await?;
    db.execute("INSERT INTO identity.users(email,first_name,last_name,password_hash) VALUES ('a@b.test','A','B','synthetic')").await?;
    db.execute(
        "INSERT INTO identity.password_reset_tokens(user_id,token_hash,expires_at)
        SELECT id,'synthetic',now()+interval '1 hour' FROM identity.users LIMIT 1",
    )
    .await?;
    Migrator::new(Path::new("./migrations"))
        .await?
        .run(&mut db)
        .await?;
    db.execute("SELECT pg_temp.verify((SELECT count(*) FROM identity.password_reset_tokens)=1,'lost link')").await?;
    db.execute(include_str!("database/catalog.sql")).await?;
    Ok(())
}

#[path = "database/identity_http.rs"]
mod identity_http;
