use super::*;

pub trait ResetEmail: Send + Sync {
    fn deliver(
        &self,
        recipient: String,
        link: Secret,
    ) -> impl Future<Output = AccessResult<()>> + Send;
}

pub trait Recovery: UserRepository {
    fn issue_reset(
        &self,
        email: &str,
        digest: [u8; 32],
        ttl: u32,
    ) -> impl Future<Output = Result<bool>> + Send;
    fn claimable(&self, digest: [u8; 32]) -> impl Future<Output = Result<bool>> + Send;
}

impl<R: Recovery + Sessions, H: Passwords, T: Tokens, M: ResetEmail> Identity<R, H, T, M> {
    pub async fn forgot(&self, email: &str) -> AccessResult<()> {
        let email = normalize_email(email).ok_or(AccessError::Invalid)?;
        self.forgot.admit(&email)?;
        let mut page = self
            .policy
            .reset_page
            .clone()
            .ok_or(AccessError::Unavailable)?;
        let issued = self.tokens.issue(Purpose::Reset)?;
        if self
            .repo
            .issue_reset(&email, issued.digest, self.policy.reset_secs)
            .await?
        {
            page.set_fragment(Some(&issued.raw));
            // No provider call under a transaction. Acceptance cannot reveal mailbox state.
            if self
                .mail
                .deliver(email, Secret::new(page.into()))
                .await
                .is_err()
            {
                tracing::error!("password reset capture failed");
            }
        }
        Ok(())
    }

    pub async fn reset(&self, token: Secret, password: Secret) -> AccessResult<()> {
        self.reset.admit(&token)?;
        let digest = self
            .tokens
            .digest(Purpose::Reset, &token)
            .map_err(|_| AccessError::Invalid)?;
        if !self.repo.claimable(digest).await? {
            return Err(AccessError::Invalid);
        }
        let hash = self.new_password(&password).await?;
        let user = self
            .repo
            .consume_reset(&digest, hash)
            .await
            .map_err(|e| match e {
                PersistenceError::NotFound => AccessError::Invalid,
                _ => e.into(),
            })?;
        tracing::info!(%user,"password reset completed and all sessions revoked");
        Ok(())
    }
}
