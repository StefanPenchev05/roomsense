pub(crate) mod postgres;

use crate::application::Result;
use chrono::{DateTime, Utc};
use uuid::Uuid;

pub struct Window {
    start: DateTime<Utc>,
    end: DateTime<Utc>,
}

impl Window {
    pub fn new(start: DateTime<Utc>, end: DateTime<Utc>) -> Option<Self> {
        (start < end).then_some(Self { start, end })
    }
}

/// Evidence only. A consumer must check coverage and freshness across all calendars.
pub struct CalendarEvidence {
    pub calendar: Uuid,
    pub last_success: Option<DateTime<Utc>>,
    pub covers_window: bool,
    pub has_reservation: bool,
}

pub trait CalendarReadings: Send + Sync {
    fn evidence(
        &self,
        room: Uuid,
        window: &Window,
    ) -> impl Future<Output = Result<Vec<CalendarEvidence>>> + Send;
}
