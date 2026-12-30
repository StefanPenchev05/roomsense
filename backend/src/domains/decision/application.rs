use super::domain::{Evaluation, RecommendationRun};
use crate::application::{PersistenceError, Result};
use serde_json::Value;
use uuid::Uuid;

/// Transport-neutral evidence document, validated before the adapter starts writing.
pub struct Snapshot {
    pub(super) version: i32,
    pub(super) inputs: Value,
}

impl Snapshot {
    pub fn new(version: i32, inputs: Value) -> Option<Self> {
        let valid = version > 0
            && ["rooms", "measurements", "availability"]
                .iter()
                .all(|key| inputs.get(*key).is_some_and(Value::is_array));
        valid.then_some(Self { version, inputs })
    }
}

pub trait RecommendationRepository: Send + Sync {
    fn save(
        &self,
        run: &RecommendationRun,
        snapshot: &Snapshot,
    ) -> impl Future<Output = Result<Uuid>> + Send;
}

pub struct Recommendations<R>(pub(crate) R);
impl<R: RecommendationRepository> Recommendations<R> {
    pub async fn record(&self, result: Evaluation, snapshot: Snapshot) -> Result<Uuid> {
        let run = RecommendationRun::validate(result).ok_or(PersistenceError::InvalidInput)?;
        self.0.save(&run, &snapshot).await
    }
}
