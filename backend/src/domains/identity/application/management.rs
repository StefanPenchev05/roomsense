use super::super::domain::name;
use super::*;

#[derive(Debug, Clone, Copy)]
pub enum AdminChange {
    Role(Role),
    Active(bool),
}

impl AdminChange {
    pub fn permission(self) -> Permission {
        match self {
            Self::Role(_) => Permission::ManageRoles,
            Self::Active(_) => Permission::ManageUsers,
        }
    }
}

pub trait Management: Sessions {
    fn rename(
        &self,
        actor: &Principal,
        first: String,
        last: String,
    ) -> impl Future<Output = Result<()>> + Send;
    fn change(
        &self,
        actor: &Principal,
        expected: PasswordHash,
        hash: PasswordHash,
    ) -> impl Future<Output = Result<()>> + Send;
    fn directory(
        &self,
        after: Option<Uuid>,
        only: Option<Uuid>,
    ) -> impl Future<Output = Result<Vec<Account>>> + Send;
    fn administer(
        &self,
        actor: &Principal,
        target: Uuid,
        change: AdminChange,
    ) -> impl Future<Output = Result<()>> + Send;
}

impl<R: Management, H: Passwords, T: Tokens, M> Identity<R, H, T, M> {
    pub async fn rename(&self, actor: &Principal, first: &str, last: &str) -> AccessResult<()> {
        actor.require(Permission::EditAccount(actor.id()))?;
        self.repo
            .rename(
                actor,
                name(first).ok_or(AccessError::Invalid)?,
                name(last).ok_or(AccessError::Invalid)?,
            )
            .await?;
        Ok(())
    }

    pub async fn change_password(
        &self,
        actor: &Principal,
        current: Secret,
        new: Secret,
    ) -> AccessResult<()> {
        actor.require(Permission::EditAccount(actor.id()))?;
        let email = actor.account.user.email();
        self.login.admit(email)?;
        let record = self
            .repo
            .credentials(email)
            .await?
            .ok_or(AccessError::Unauthorized)?;
        if record.account.user.id() != actor.id()
            || !self.passwords.verify(&current, Some(&record.hash)).await?
        {
            tracing::warn!(user=%actor.id(),"password change verification failed");
            return Err(AccessError::Unauthorized);
        }
        if current == new {
            return Err(AccessError::Invalid);
        }
        let hash = self.new_password(&new).await?;
        self.repo.change(actor, record.hash, hash).await?;
        tracing::info!(user=%actor.id(),"password changed and other sessions revoked");
        Ok(())
    }

    pub async fn users(
        &self,
        actor: &Principal,
        after: Option<Uuid>,
    ) -> AccessResult<Vec<Account>> {
        actor.require(Permission::ReadUsers)?;
        Ok(self.repo.directory(after, None).await?)
    }

    pub async fn user(&self, actor: &Principal, id: Uuid) -> AccessResult<Account> {
        actor.require(Permission::ReadUsers)?;
        Ok(self
            .repo
            .directory(None, Some(id))
            .await?
            .pop()
            .ok_or(PersistenceError::NotFound)?)
    }

    pub async fn administer(
        &self,
        actor: &Principal,
        target: Uuid,
        change: AdminChange,
    ) -> AccessResult<()> {
        actor.require(change.permission())?;
        // Never allow an administrator to remove the last independent approver (the actor).
        if actor.id() == target {
            tracing::warn!(%target,"self administration denied");
            return Err(AccessError::Forbidden);
        }
        self.repo.administer(actor, target, change).await?;
        tracing::info!(actor=%actor.id(),%target,?change,"account access changed");
        Ok(())
    }
}
