use super::domain::{ProfileName, Selection};
use crate::application::{PersistenceError, Result};
use uuid::Uuid;

pub trait ProfileRepository: Send + Sync {
    fn update(
        &self,
        owner: Uuid,
        profile: Uuid,
        name: Option<ProfileName>,
        selection: Selection,
    ) -> impl Future<Output = Result<()>> + Send;
}

pub struct Profiles<R>(pub(crate) R);

impl<R: ProfileRepository> Profiles<R> {
    /// Update the mutable profile header only. Published version contents remain frozen.
    pub async fn edit(
        &self,
        owner: Uuid,
        profile: Uuid,
        name: Option<String>,
        selection: Selection,
    ) -> Result<()> {
        let name = name
            .map(|value| ProfileName::new(value).ok_or(PersistenceError::InvalidInput))
            .transpose()?;
        if name.is_none() && matches!(selection, Selection::Keep) {
            return Err(PersistenceError::InvalidInput);
        }
        self.0.update(owner, profile, name, selection).await
    }
}
