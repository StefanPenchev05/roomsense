pub(crate) mod postgres;

use crate::application::Result;
use uuid::Uuid;

/// Current directory projection. An unknown seat count remains distinct from zero.
pub struct RoomSummary {
    pub id: Uuid,
    pub building_code: String,
    pub code: String,
    pub name: String,
    pub capacity: Option<u32>,
}

pub trait RoomDirectory: Send + Sync {
    fn active_rooms(&self) -> impl Future<Output = Result<Vec<RoomSummary>>> + Send;
}
