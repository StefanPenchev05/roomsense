use super::{RoomDirectory, RoomSummary};
use crate::application::{PersistenceError, Result};
use sqlx::PgPool;
use uuid::Uuid;

pub struct PgRooms(pub(crate) PgPool);

#[derive(sqlx::FromRow)]
struct DirectoryRow {
    id: Uuid,
    building_code: String,
    code: String,
    name: String,
    capacity: Option<i32>,
}

impl TryFrom<DirectoryRow> for RoomSummary {
    type Error = PersistenceError;

    fn try_from(row: DirectoryRow) -> Result<Self> {
        let capacity = row
            .capacity
            .map(u32::try_from)
            .transpose()
            .map_err(|_| PersistenceError::Internal)?;
        Ok(Self {
            id: row.id,
            building_code: row.building_code,
            code: row.code,
            name: row.name,
            capacity,
        })
    }
}

impl RoomDirectory for PgRooms {
    async fn active_rooms(&self) -> Result<Vec<RoomSummary>> {
        sqlx::query_as::<_, DirectoryRow>(
            "SELECT r.id,b.code AS building_code,r.code,r.name,r.capacity
             FROM rooms.rooms r JOIN rooms.buildings b ON b.id=r.building_id
             WHERE r.archived_at IS NULL ORDER BY b.code,r.code",
        )
        .fetch_all(&self.0)
        .await?
        .into_iter()
        .map(TryInto::try_into)
        .collect()
    }
}
