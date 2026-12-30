use super::{application::AssignmentRepository, domain::Assignment};
use crate::application::{PersistenceError, Result};
use chrono::{DateTime, Utc};
use sqlx::PgPool;
use uuid::Uuid;

pub struct PgAssignments(pub(crate) PgPool);

#[derive(sqlx::FromRow)]
struct AssignmentRow {
    id: Uuid,
    device_id: Uuid,
    room_id: Uuid,
    assigned_from: DateTime<Utc>,
    assigned_until: Option<DateTime<Utc>>,
}

impl TryFrom<AssignmentRow> for Assignment {
    type Error = PersistenceError;
    fn try_from(row: AssignmentRow) -> Result<Self> {
        Self::restore(
            row.id,
            row.device_id,
            row.room_id,
            row.assigned_from,
            row.assigned_until,
        )
        .ok_or(PersistenceError::Internal)
    }
}

impl AssignmentRepository for PgAssignments {
    async fn current(&self, device: Uuid) -> Result<Assignment> {
        sqlx::query_as::<_, AssignmentRow>(
            "SELECT id, device_id, room_id, assigned_from, assigned_until
             FROM devices.device_assignments WHERE device_id=$1 AND assigned_until IS NULL",
        )
        .bind(device)
        .fetch_one(&self.0)
        .await?
        .try_into()
    }

    async fn replace(
        &self,
        current: &Assignment,
        destination: Uuid,
        at: DateTime<Utc>,
    ) -> Result<Assignment> {
        let mut tx = self.0.begin().await?;
        // The conditional update locks the old deployment and detects stale callers.
        let closed = sqlx::query(
            "UPDATE devices.device_assignments SET assigned_until=$3
             WHERE id=$1 AND device_id=$2 AND assigned_until IS NULL",
        )
        .bind(current.id())
        .bind(current.device())
        .bind(at)
        .execute(&mut *tx)
        .await?;
        if closed.rows_affected() != 1 {
            return Err(PersistenceError::Conflict);
        }
        let next = sqlx::query_as::<_, AssignmentRow>(
            "INSERT INTO devices.device_assignments (device_id,room_id,assigned_from)
             SELECT $1, id, $3 FROM rooms.rooms WHERE id=$2 AND archived_at IS NULL FOR SHARE
             RETURNING id, device_id, room_id, assigned_from, assigned_until",
        )
        .bind(current.device())
        .bind(destination)
        .bind(at)
        .fetch_optional(&mut *tx)
        .await?
        .ok_or(PersistenceError::InvalidReference)?
        .try_into()?;
        tx.commit().await?;
        Ok(next)
    }
}
