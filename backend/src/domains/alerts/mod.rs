pub(crate) mod postgres;

use crate::application::Result;
use chrono::{DateTime, Utc};
use uuid::Uuid;

#[derive(Debug, PartialEq, Eq)]
pub enum Severity {
    Info,
    Warning,
    Critical,
}

pub struct OpenIncident {
    pub id: Uuid,
    pub severity: Severity,
    pub opened_at: DateTime<Utc>,
    pub acknowledged_by_user: bool,
}

pub trait OpenAlerts: Send + Sync {
    fn for_room(
        &self,
        room: Uuid,
        user: Uuid,
    ) -> impl Future<Output = Result<Vec<OpenIncident>>> + Send;
}
