use super::repositories::fixture;
use anyhow::Result;
use roomsense_backend::domains::{
    alerts::{OpenAlerts, Severity},
    availability::{CalendarReadings, Window},
    rooms::RoomDirectory,
};
use sqlx::Executor;
use uuid::Uuid;

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn directory_incidents_and_calendar_evidence_preserve_unknowns() -> Result<()> {
    let (state, mut db) = fixture("projections").await?;
    let services = state.services()?;
    db.execute("UPDATE rooms.rooms SET archived_at=now() WHERE code='B'")
        .await?;
    let rooms = services.rooms.active_rooms().await?;
    assert_eq!(rooms.len(), 1);
    let room = rooms[0].id;
    assert_eq!(rooms[0].code, "A");
    assert_eq!(rooms[0].capacity, None);

    db.execute(include_str!("events.sql")).await?;
    let user: Uuid = sqlx::query_scalar("SELECT id FROM identity.users WHERE first_name='Ada'")
        .fetch_one(&mut db)
        .await?;
    let open = services.alerts.for_room(room, user).await?;
    assert_eq!(open.len(), 1);
    assert_eq!(open[0].severity, Severity::Info);
    assert!(!open[0].acknowledged_by_user);
    sqlx::query("INSERT INTO alerts.acknowledgements (alert_id,user_id) VALUES ($1,$2)")
        .bind(open[0].id)
        .bind(user)
        .execute(&mut db)
        .await?;
    assert!(services.alerts.for_room(room, user).await?[0].acknowledged_by_user);

    let start = "2024-01-01T09:00:00Z".parse()?;
    let end = "2024-01-01T10:00:00Z".parse()?;
    assert!(Window::new(start, start).is_none());
    let window = Window::new(start, end).unwrap();
    let evidence = services.calendars.evidence(room, &window).await?;
    assert!(evidence[0].has_reservation);
    assert!(!evidence[0].covers_window);
    db.execute("INSERT INTO availability.sync_state(calendar_id,last_attempt_at,last_success_at,coverage_start,coverage_end)
                SELECT id,now(),now(),'2024-01-01Z','2024-01-02Z' FROM availability.room_calendars").await?;
    let next = Window::new(end, end + chrono::Duration::minutes(20)).unwrap();
    let covered = services.calendars.evidence(room, &next).await?;
    assert!(covered[0].covers_window);
    assert!(!covered[0].has_reservation);
    state.close().await;
    Ok(())
}
