use super::domain::{Account, Permission, Principal, Role, Session, Status, normalize_email};
use crate::{
    application::{AccessError, AccessResult, Purpose, Secret, Tokens},
    budget::Budget,
    config::AuthConfig,
};
mod sessions;
pub use sessions::*;

use super::domain::{AccountDetails, PasswordHash, User};
use crate::application::{PersistenceError, Result};
use uuid::Uuid;

pub trait UserRepository: Send + Sync {
    fn create_with_role(
        &self,
        details: AccountDetails,
        hash: PasswordHash,
        role: &str,
        status: Status,
    ) -> impl Future<Output = Result<User>> + Send;
    fn by_email(&self, email: &str) -> impl Future<Output = Result<Option<User>>> + Send;
    fn consume_reset(
        &self,
        digest: &[u8],
        hash: PasswordHash,
    ) -> impl Future<Output = Result<Uuid>> + Send;
}

/// Trusted persistence facade for precomputed verifiers. No HTTP handler accepts
/// these arguments. Public workflows enter through Identity instead.
pub struct Accounts<R>(pub(crate) R);

impl<R: UserRepository> Accounts<R> {
    pub async fn register(
        &self,
        email: &str,
        first: &str,
        last: &str,
        verifier: String,
        role: &str,
    ) -> Result<User> {
        if matches!(
            Role::parse(role),
            Some(Role::Administrator | Role::Operator)
        ) {
            return Err(PersistenceError::InvalidReference);
        }
        let details = AccountDetails::new(email.into(), first.into(), last.into())
            .ok_or(PersistenceError::InvalidInput)?;
        let hash = PasswordHash::new(verifier).ok_or(PersistenceError::InvalidInput)?;
        self.0
            .create_with_role(details, hash, role, Status::Pending)
            .await
    }

    pub async fn find(&self, email: &str) -> Result<Option<User>> {
        self.0.by_email(email.trim()).await
    }

    pub async fn reset_password(&self, digest: &[u8], verifier: String) -> Result<Uuid> {
        if digest.is_empty() {
            return Err(PersistenceError::InvalidInput);
        }
        let hash = PasswordHash::new(verifier).ok_or(PersistenceError::InvalidInput)?;
        self.0.consume_reset(digest, hash).await
    }
}

pub trait Passwords: Send + Sync {
    fn hash(&self, password: &Secret) -> impl Future<Output = AccessResult<PasswordHash>> + Send;
    /// Unknown accounts do equivalent work and always fail.
    fn verify(
        &self,
        password: &Secret,
        encoded: Option<&PasswordHash>,
    ) -> impl Future<Output = AccessResult<bool>> + Send;
    fn needs_rehash(&self, encoded: &PasswordHash) -> bool;
}

pub fn accepts_password(password: &str, minimum: u32) -> bool {
    password.len() <= 1024 && password.chars().count() >= minimum as usize
}

pub struct Identity<R, H, T, M> {
    pub(crate) mail: M,
    pub(crate) forgot: Budget,
    pub(crate) reset: Budget,
    pub(crate) repo: R,
    pub(crate) passwords: H,
    pub(crate) tokens: T,
    pub(crate) policy: AuthConfig,
    pub(crate) initial: Status,
    pub(crate) login: Budget,
    pub(crate) signup: Budget,
}

mod management;
pub use management::*;
mod recovery;
pub use recovery::*;
