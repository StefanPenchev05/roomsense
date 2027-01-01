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

use super::domain::{Credential, DevicePrincipal};
use crate::{
    application::{AccessError, AccessResult, Purpose, Secret, Tokens},
    budget::Budget,
    domains::identity::domain::{Permission, Principal},
};

pub trait CredentialRepository: Send + Sync {
    fn lookup(
        &self,
        digest: [u8; 32],
    ) -> impl Future<Output = Result<Option<DevicePrincipal>>> + Send;
    fn list(&self, device: Uuid) -> impl Future<Output = Result<Vec<Credential>>> + Send;
    fn rotate(
        &self,
        actor: &Principal,
        device: Uuid,
        digest: [u8; 32],
        ttl: Option<u32>,
    ) -> impl Future<Output = Result<Credential>> + Send;
    fn revoke(
        &self,
        actor: &Principal,
        device: Uuid,
        id: Uuid,
    ) -> impl Future<Output = Result<()>> + Send;
    fn deactivate(
        &self,
        actor: &Principal,
        device: Uuid,
    ) -> impl Future<Output = Result<()>> + Send;
}

pub struct DeviceAccess<R, T> {
    pub(crate) repo: R,
    pub(crate) tokens: T,
    pub(crate) attempts: Budget,
}

impl<R: CredentialRepository, T: Tokens> DeviceAccess<R, T> {
    pub async fn authenticate(&self, token: &str) -> AccessResult<DevicePrincipal> {
        self.attempts.admit(token)?;
        let digest = self.tokens.digest(Purpose::Device, token)?;
        let principal = self
            .repo
            .lookup(digest)
            .await?
            .ok_or(AccessError::Unauthorized)?;
        tracing::debug!(device=%principal.id(),"device authenticated");
        Ok(principal)
    }

    pub async fn list(&self, actor: &Principal, device: Uuid) -> AccessResult<Vec<Credential>> {
        actor.require(Permission::ManageCredentials)?;
        Ok(self.repo.list(device).await?)
    }

    pub async fn issue(
        &self,
        actor: &Principal,
        device: Uuid,
        ttl: Option<u32>,
    ) -> AccessResult<(Credential, Secret)> {
        actor.require(Permission::ManageCredentials)?;
        if ttl.is_some_and(|s| !(60..=31536000).contains(&s)) {
            return Err(AccessError::Invalid);
        }
        let issued = self.tokens.issue(Purpose::Device)?;
        let credential = self.repo.rotate(actor, device, issued.digest, ttl).await?;
        tracing::info!(actor=%actor.id(),%device,credential=%credential.id,"device credential issued and predecessors revoked");
        Ok((credential, issued.raw))
    }

    pub async fn revoke(&self, actor: &Principal, device: Uuid, id: Uuid) -> AccessResult<()> {
        actor.require(Permission::ManageCredentials)?;
        self.repo.revoke(actor, device, id).await?;
        tracing::info!(actor=%actor.id(),%device,credential=%id,"device credential revoked");
        Ok(())
    }

    pub async fn deactivate(&self, actor: &Principal, device: Uuid) -> AccessResult<()> {
        actor.require(Permission::ManageDevices)?;
        self.repo.deactivate(actor, device).await?;
        tracing::info!(actor=%actor.id(),%device,"device deactivated and credentials revoked");
        Ok(())
    }
}
