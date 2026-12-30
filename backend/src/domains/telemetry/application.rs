use chrono::{DateTime, Utc};
use uuid::Uuid;

use super::domain::{Envelope, Reading, Transmission};
use crate::application::{PersistenceError, Result};

#[derive(Debug, PartialEq, Eq)]
pub enum Receipt {
    Stored { room: Uuid },
    Duplicate,
}

pub trait MeasurementRepository: Send + Sync {
    fn persist(&self, envelope: &Envelope) -> impl Future<Output = Result<Receipt>> + Send;
}

#[derive(Debug, PartialEq)]
pub struct CurrentReading {
    pub device: Uuid,
    pub channel: i16,
    pub measured_at: DateTime<Utc>,
    pub reading: Reading,
}

/// Projection for the current placement only. The caller supplies the freshness policy.
pub trait RoomReadings: Send + Sync {
    fn latest(
        &self,
        room: Uuid,
        as_of: DateTime<Utc>,
    ) -> impl Future<Output = Result<Vec<CurrentReading>>> + Send;
}

pub struct Telemetry<R>(pub(crate) R);

impl<R: MeasurementRepository> Telemetry<R> {
    pub async fn record(&self, transmission: Transmission) -> Result<Receipt> {
        let envelope = Envelope::validate(transmission).ok_or(PersistenceError::InvalidInput)?;
        self.0.persist(&envelope).await
    }
}
