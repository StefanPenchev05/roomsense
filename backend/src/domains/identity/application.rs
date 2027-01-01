use super::domain::{AccountDetails, PasswordHash, User};
use crate::application::{PersistenceError, Result};
use uuid::Uuid;

pub trait UserRepository: Send + Sync {
    fn create_with_role(
        &self,
        details: AccountDetails,
        hash: PasswordHash,
        role: &str,
    ) -> impl Future<Output = Result<User>> + Send;
    fn by_email(&self, email: &str) -> impl Future<Output = Result<Option<User>>> + Send;
    fn consume_reset(
        &self,
        digest: &[u8],
        hash: PasswordHash,
    ) -> impl Future<Output = Result<Uuid>> + Send;
}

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
        let details = AccountDetails::new(email.into(), first.into(), last.into())
            .ok_or(PersistenceError::InvalidInput)?;
        let hash = PasswordHash::new(verifier).ok_or(PersistenceError::InvalidInput)?;
        self.0.create_with_role(details, hash, role).await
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

use crate::application::{AccessResult, Secret};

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
