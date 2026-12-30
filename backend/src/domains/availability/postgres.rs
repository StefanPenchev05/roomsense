use super::{CalendarEvidence, CalendarReadings, Window};
use crate::application::Result;
use chrono::{DateTime, Utc};
use sqlx::PgPool;
use uuid::Uuid;

pub struct PgCalendars(pub(crate) PgPool);

#[derive(sqlx::FromRow)]
struct CalendarRow {
    id: Uuid,
    last_success_at: Option<DateTime<Utc>>,
    covered: bool,
    overlap: bool,
}

impl From<CalendarRow> for CalendarEvidence {
    fn from(row: CalendarRow) -> Self {
        Self {
            calendar: row.id,
            last_success: row.last_success_at,
            covers_window: row.covered,
            has_reservation: row.overlap,
        }
    }
}

impl CalendarReadings for PgCalendars {
    async fn evidence(&self, room: Uuid, window: &Window) -> Result<Vec<CalendarEvidence>> {
        let rows = sqlx::query_as::<_,CalendarRow>(
            "SELECT c.id,s.last_success_at,
                coalesce(s.failure_count=0 AND s.last_success_at IS NOT NULL
                         AND s.coverage_start<=$2 AND s.coverage_end>=$3,false) AS covered,
                EXISTS (SELECT FROM availability.calendar_events e
                        WHERE e.calendar_id=c.id AND e.status<>'cancelled'
                          AND tstzrange(e.starts_at,e.ends_at,'[)') && tstzrange($2,$3,'[)')) AS overlap
             FROM availability.room_calendars c
             LEFT JOIN availability.sync_state s ON s.calendar_id=c.id
             WHERE c.room_id=$1 ORDER BY c.id"
        ).bind(room).bind(window.start).bind(window.end).fetch_all(&self.0).await?;
        Ok(rows.into_iter().map(Into::into).collect())
    }
}
