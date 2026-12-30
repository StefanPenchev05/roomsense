use super::domain::Assignment;
use crate::application::{PersistenceError, Result};
use chrono::{DateTime, Utc};
use uuid::Uuid;

pub trait AssignmentRepository: Send + Sync {
    fn current(&self, device: Uuid) -> impl Future<Output = Result<Assignment>> + Send;
    fn replace(
        &self,
        current: &Assignment,
        destination: Uuid,
        at: DateTime<Utc>,
    ) -> impl Future<Output = Result<Assignment>> + Send;
}

pub struct Placements<R>(pub(crate) R);

impl<R: AssignmentRepository> Placements<R> {
    pub async fn reassign(
        &self,
        device: Uuid,
        expected_assignment: Uuid,
        destination: Uuid,
        at: DateTime<Utc>,
    ) -> Result<Assignment> {
        let current = self.0.current(device).await?;
        if current.id() != expected_assignment {
            return Err(PersistenceError::Conflict);
        }
        if !current.can_close_at(at) {
            return Err(PersistenceError::InvalidInput);
        }
        self.0.replace(&current, destination, at).await
    }
}
