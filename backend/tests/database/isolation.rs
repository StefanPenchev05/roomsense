use super::{fresh_database, runtime::config};
use anyhow::Result;
use roomsense_backend::{application::PersistenceError, infrastructure::database::Database};
use sqlx::{Connection, Executor};

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn snapshots_and_concurrent_write_failures_are_distinct() -> Result<()> {
    let (mut writer, _) = fresh_database("snapshots").await?;
    writer.execute(include_str!("fixtures.sql")).await?;
    let db = Database::open(&config("snapshots", 1)?)?;
    let seats = "SELECT capacity FROM rooms.rooms WHERE code='A'";
    for level in ["READ COMMITTED", "REPEATABLE READ", "SERIALIZABLE"] {
        writer
            .execute("UPDATE rooms.rooms SET capacity=20 WHERE code='A'")
            .await?;
        let mut reader = db.pool().begin().await?;
        // Only fixed SQL constants from this test control the isolation level.
        reader
            .execute(format!("SET TRANSACTION ISOLATION LEVEL {level}").as_str())
            .await?;
        let before: i32 = sqlx::query_scalar(seats).fetch_one(&mut *reader).await?;
        assert_eq!(before, 20);
        writer
            .execute("UPDATE rooms.rooms SET capacity=21 WHERE code='A'")
            .await?;
        let after: i32 = sqlx::query_scalar(seats).fetch_one(&mut *reader).await?;
        if level == "READ COMMITTED" {
            assert_eq!(after, 21);
        } else {
            assert_eq!(after, 20);
            let error = reader
                .execute("UPDATE rooms.rooms SET capacity=22 WHERE code='A'")
                .await
                .unwrap_err();
            assert_eq!(
                error.as_database_error().unwrap().code().as_deref(),
                Some("40001")
            );
            assert_eq!(PersistenceError::from(error), PersistenceError::Retryable);
        }
        reader.rollback().await?;
    }
    db.close().await;
    Ok(())
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn postgres_aborts_one_deadlock_participant_and_releases_locks() -> Result<()> {
    let (mut admin, _) = fresh_database("deadlock").await?;
    admin.execute(include_str!("fixtures.sql")).await?;
    let db = Database::open(&config("deadlock", 1)?)?;
    let mut left = admin.begin().await?;
    let mut right = db.pool().begin().await?;
    left.execute("SET LOCAL deadlock_timeout='100ms'").await?;
    right.execute("SET LOCAL deadlock_timeout='100ms'").await?;
    let a = "SELECT id FROM rooms.rooms WHERE code='A' FOR UPDATE";
    let b = "SELECT id FROM rooms.rooms WHERE code='B' FOR UPDATE";
    left.execute(a).await?;
    right.execute(b).await?;
    let results = tokio::join!(left.execute(b), right.execute(a));
    let victim = match results {
        (Ok(_), Err(error)) | (Err(error), Ok(_)) => error,
        _ => panic!("expected exactly one deadlock victim"),
    };
    assert_eq!(
        victim.as_database_error().unwrap().code().as_deref(),
        Some("40P01")
    );
    assert_eq!(PersistenceError::from(victim), PersistenceError::Retryable);
    left.rollback().await?;
    right.rollback().await?;
    db.check().await?;
    db.close().await;
    Ok(())
}
