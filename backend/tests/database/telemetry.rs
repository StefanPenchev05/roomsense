use super::repositories::fixture;
use anyhow::Result;
use chrono::{DateTime, Utc};
use roomsense_backend::{
    application::PersistenceError,
    domains::telemetry::{
        application::{Receipt, RoomReadings},
        domain::{Reading, Transmission},
    },
};
use uuid::Uuid;

fn event(device: Uuid, key: &str, time: DateTime<Utc>, value: f64) -> Transmission {
    Transmission {
        device,
        message_id: key.into(),
        schema_version: 1,
        payload_hash: value.to_be_bytes().to_vec(),
        observed_at: Some(time),
        received_at: time,
        samples: vec![
            (1, Reading::Valid(value)),
            (2, Reading::Missing),
            (3, Reading::Invalid),
        ],
    }
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn concurrent_retries_ordering_and_historical_placement() -> Result<()> {
    let (state, mut db) = fixture("intake").await?;
    let services = state.services()?;
    let intake = &services.telemetry;
    let (device,assignment,room,destination):(Uuid,Uuid,Uuid,Uuid) = sqlx::query_as(
        "SELECT device_id,id,room_id,(SELECT id FROM rooms.rooms WHERE code='B') FROM devices.device_assignments"
    ).fetch_one(&mut db).await?;
    let at = "2024-01-03T00:00:00Z".parse::<DateTime<Utc>>()?;
    let later = at + chrono::Duration::days(1);
    let (a, b) = tokio::join!(
        intake.record(event(device, "m2", at, 20.0)),
        intake.record(event(device, "m2", at, 20.0))
    );
    let receipts = [a?, b?];
    assert!(receipts.contains(&Receipt::Stored { room }));
    assert!(receipts.contains(&Receipt::Duplicate));
    assert_eq!(
        intake.record(event(device, "m2", at, 21.0)).await,
        Err(PersistenceError::Conflict)
    );
    intake.record(event(device, "m1", at, 19.0)).await?;
    intake
        .record(event(device, "late", at - chrono::Duration::hours(1), 15.0))
        .await?;
    let latest = services.room_readings.latest(room, at).await?;
    assert_eq!(latest.len(), 3);
    assert_eq!(latest[0].reading, Reading::Valid(20.0));
    assert_eq!(latest[1].reading, Reading::Missing);
    assert_eq!(latest[2].reading, Reading::Invalid);
    services
        .placements
        .reassign(device, assignment, destination, later)
        .await?;
    assert!(services.room_readings.latest(room, later).await?.is_empty());
    assert!(
        services
            .room_readings
            .latest(destination, later)
            .await?
            .is_empty()
    );
    let mut clockless = event(device, "m3", later, 22.0);
    clockless.observed_at = None;
    assert_eq!(
        intake.record(clockless).await?,
        Receipt::Stored { room: destination }
    );
    let count: i64 =
        sqlx::query_scalar("SELECT count(*) FROM telemetry.measurements_20240101 WHERE room_id=$1")
            .bind(room)
            .fetch_one(&mut db)
            .await?;
    assert_eq!(count, 9);
    assert_eq!(
        services.room_readings.latest(destination, later).await?[0].reading,
        Reading::Valid(22.0)
    );
    state.close().await;
    Ok(())
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn identical_concurrent_deliveries_claim_each_key_once() -> Result<()> {
    let (state, mut db) = fixture("same_origin").await?;
    let intake = &state.services()?.telemetry;
    let device: Uuid = sqlx::query_scalar("SELECT id FROM devices.devices")
        .fetch_one(&mut db)
        .await?;
    let at = "2024-01-03T00:00:00Z".parse()?;
    // Equal receipt times make the contenders collide on the origin index as well.
    for i in 0..32 {
        let key = format!("retry-{i}");
        let record = || intake.record(event(device, &key, at, 20.0));
        let (a, b, c, d) = tokio::join!(record(), record(), record(), record());
        let receipts = [a?, b?, c?, d?];
        assert_eq!(
            receipts
                .iter()
                .filter(|r| **r == Receipt::Duplicate)
                .count(),
            3
        );
    }
    let rows: (i64, i64, i64) = sqlx::query_as(
        "SELECT (SELECT count(*) FROM telemetry.ingested_messages),
                (SELECT count(*) FROM telemetry.measurements),
                (SELECT count(*) FROM telemetry.latest_measurements)",
    )
    .fetch_one(&mut db)
    .await?;
    assert_eq!(rows, (32, 96, 3));
    state.close().await;
    Ok(())
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn future_observations_cannot_displace_current_readings_or_reserve_a_key() -> Result<()> {
    let (state, mut db) = fixture("future_clock").await?;
    let services = state.services()?;
    let (device, room): (Uuid, Uuid) =
        sqlx::query_as("SELECT device_id, room_id FROM devices.device_assignments")
            .fetch_one(&mut db)
            .await?;
    let now = "2024-01-03T00:00:00Z".parse()?;
    let intake = &services.telemetry;
    intake.record(event(device, "current", now, 19.0)).await?;
    let mut future = event(device, "next", now, 30.0);
    future.observed_at = Some(now + chrono::Duration::days(1));
    assert_eq!(
        intake.record(future).await,
        Err(PersistenceError::InvalidInput)
    );
    assert_eq!(
        services.room_readings.latest(room, now).await?[0].reading,
        Reading::Valid(19.0)
    );
    assert_eq!(
        intake.record(event(device, "next", now, 20.0)).await?,
        Receipt::Stored { room }
    );
    state.close().await;
    Ok(())
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn rejected_channel_and_unprovisioned_week_roll_back_the_claim() -> Result<()> {
    let (state, mut db) = fixture("rejected").await?;
    let intake = &state.services()?.telemetry;
    let device: Uuid = sqlx::query_scalar("SELECT id FROM devices.devices")
        .fetch_one(&mut db)
        .await?;
    let at = "2024-01-03T00:00:00Z".parse()?;
    let mut invalid = event(device, "retry", at, 23.0);
    invalid.samples.push((30000, Reading::Missing));
    assert_eq!(
        intake.record(invalid).await,
        Err(PersistenceError::InvalidReference)
    );
    let future = event(device, "future", "2099-01-01T00:00:00Z".parse()?, 18.0);
    assert_eq!(
        intake.record(future).await,
        Err(PersistenceError::Incompatible)
    );
    let empty:bool=sqlx::query_scalar("SELECT NOT EXISTS(SELECT FROM telemetry.ingested_messages)
        AND NOT EXISTS(SELECT FROM telemetry.measurements) AND NOT EXISTS(SELECT FROM telemetry.latest_measurements)")
        .fetch_one(&mut db).await?;
    assert!(empty);
    assert!(matches!(
        intake.record(event(device, "retry", at, 23.0)).await?,
        Receipt::Stored { .. }
    ));
    state.close().await;
    Ok(())
}
