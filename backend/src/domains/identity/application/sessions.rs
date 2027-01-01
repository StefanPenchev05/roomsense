use super::*;

pub struct LoginRecord {
    pub account: Account,
    pub hash: PasswordHash,
}

pub struct Login {
    pub token: Secret,
    pub session: Session,
}

pub enum Revocation {
    Selected(Uuid),
    Others,
}

pub trait Sessions: UserRepository {
    fn credentials(&self, email: &str) -> impl Future<Output = Result<Option<LoginRecord>>> + Send;
    fn start(
        &self,
        record: LoginRecord,
        upgrade: Option<PasswordHash>,
        digest: [u8; 32],
        ttl: u32,
        limit: u32,
    ) -> impl Future<Output = Result<Session>> + Send;
    fn authenticate(
        &self,
        digest: [u8; 32],
        activity: u32,
    ) -> impl Future<Output = Result<Option<Principal>>> + Send;
    fn sessions(&self, owner: Uuid) -> impl Future<Output = Result<Vec<Session>>> + Send;
    fn revoke(
        &self,
        actor: &Principal,
        which: Revocation,
    ) -> impl Future<Output = Result<u64>> + Send;
    fn cleanup(&self) -> impl Future<Output = Result<u64>> + Send;
}

impl Principal {
    pub fn require(&self, permission: Permission) -> AccessResult<()> {
        if self.allows(permission) {
            return Ok(());
        }
        tracing::warn!(actor=%self.id(),?permission,"authorization denied");
        Err(AccessError::Forbidden)
    }
    pub fn current(&self) -> AccessResult<&Account> {
        self.require(Permission::ReadAccount(self.id()))?;
        Ok(&self.account)
    }
}

impl<R: Sessions, H: Passwords, T: Tokens, M> Identity<R, H, T, M> {
    pub async fn register(
        &self,
        email: String,
        first: String,
        last: String,
        password: Secret,
    ) -> AccessResult<User> {
        let details = AccountDetails::new(email, first, last).ok_or(AccessError::Invalid)?;
        self.signup.admit(&details.email)?;
        let hash = self.new_password(&password).await?;
        let user = self
            .repo
            .create_with_role(details, hash, Role::Viewer.key(), self.initial)
            .await?;
        tracing::info!(user=%user.id(), "viewer registered");
        Ok(user)
    }

    pub(super) async fn new_password(&self, password: &Secret) -> AccessResult<PasswordHash> {
        if !accepts_password(password, self.policy.min_length) {
            return Err(AccessError::Invalid);
        }
        self.passwords.hash(password).await
    }

    pub async fn login(&self, email: &str, password: Secret) -> AccessResult<Login> {
        let email = normalize_email(email).ok_or(AccessError::Invalid)?;
        self.login.admit(&email)?;
        let candidate = self.repo.credentials(&email).await?;
        let valid = self
            .passwords
            .verify(&password, candidate.as_ref().map(|record| &record.hash))
            .await?;
        let Some(record) = candidate.filter(|r| {
            valid
                && r.account
                    .allows(Permission::ReadAccount(r.account.user.id()))
        }) else {
            tracing::warn!("login failed");
            return Err(AccessError::Unauthorized);
        };
        let upgrade = if self.passwords.needs_rehash(&record.hash) {
            Some(self.passwords.hash(&password).await?)
        } else {
            None
        };
        let issued = self.tokens.issue(Purpose::Session)?;
        let user = record.account.user.id();
        let session = self
            .repo
            .start(
                record,
                upgrade,
                issued.digest,
                self.policy.session_secs,
                self.policy.max_sessions,
            )
            .await
            .map_err(|e| match e {
                PersistenceError::NotFound => AccessError::Unauthorized,
                _ => e.into(),
            })?;
        tracing::info!(%user,session=%session.id,"login succeeded and session created");
        Ok(Login {
            session,
            token: issued.raw,
        })
    }

    pub async fn authenticate(&self, raw: &str) -> AccessResult<Principal> {
        let digest = self.tokens.digest(Purpose::Session, raw)?;
        self.repo
            .authenticate(digest, self.policy.activity_secs)
            .await?
            .ok_or(AccessError::Unauthorized)
    }

    pub async fn sessions(&self, p: &Principal) -> AccessResult<Vec<Session>> {
        p.require(Permission::ManageSessions(p.id()))?;
        Ok(self.repo.sessions(p.id()).await?)
    }

    pub async fn revoke(&self, p: &Principal, which: Revocation) -> AccessResult<()> {
        p.require(Permission::ManageSessions(p.id()))?;
        let count = self.repo.revoke(p, which).await?;
        tracing::info!(user=%p.id(),count,"sessions revoked");
        Ok(())
    }

    pub async fn cleanup(&self) -> Result<u64> {
        self.repo.cleanup().await
    }
}
