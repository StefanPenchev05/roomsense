use super::*;
use crate::domains::identity::{
    application::{LoginRecord, Revocation, Sessions},
    domain::{Account, Permission, Principal, Role, Session},
};
use chrono::{DateTime, Utc};
use sqlx::PgConnection;

#[derive(sqlx::FromRow)]
pub(super) struct AccountRow {
    #[sqlx(flatten)]
    user: UserRow,
    roles: Vec<String>,
}

impl TryFrom<AccountRow> for Account {
    type Error = PersistenceError;
    fn try_from(row: AccountRow) -> Result<Self> {
        let roles = row
            .roles
            .iter()
            .map(|r| Role::parse(r).ok_or(PersistenceError::Incompatible))
            .collect::<Result<_>>()?;
        Ok(Self {
            user: row.user.try_into()?,
            roles,
        })
    }
}

// All fragments composed here are compile-time constants. Values use binds.
pub(super) const ACCOUNT: &str = "SELECT u.id,u.email,u.first_name,u.last_name,u.status,
    ARRAY(SELECT r.name FROM identity.user_roles ur JOIN identity.roles r ON r.id=ur.role_id
          WHERE ur.user_id=u.id ORDER BY r.name) AS roles";

#[derive(sqlx::FromRow)]
struct LoginRow {
    #[sqlx(flatten)]
    account: AccountRow,
    password_hash: String,
}

#[derive(sqlx::FromRow)]
struct SessionRow {
    session_id: Uuid,
    created_at: DateTime<Utc>,
    expires_at: DateTime<Utc>,
    last_used_at: Option<DateTime<Utc>>,
    revoked_at: Option<DateTime<Utc>>,
}

impl From<SessionRow> for Session {
    fn from(row: SessionRow) -> Self {
        Self {
            id: row.session_id,
            created_at: row.created_at,
            expires_at: row.expires_at,
            last_used_at: row.last_used_at,
            revoked_at: row.revoked_at,
        }
    }
}

#[derive(sqlx::FromRow)]
struct AuthRow {
    #[sqlx(flatten)]
    account: AccountRow,
    #[sqlx(flatten)]
    session: SessionRow,
    checked_at: DateTime<Utc>,
}

pub(super) async fn revoke_all(
    conn: &mut PgConnection,
    user: Uuid,
    keep: Option<Uuid>,
) -> Result<u64> {
    Ok(sqlx::query(
        "UPDATE identity.sessions SET revoked_at=clock_timestamp()
        WHERE user_id=$1 AND revoked_at IS NULL AND id IS DISTINCT FROM $2",
    )
    .bind(user)
    .bind(keep)
    .execute(conn)
    .await?
    .rows_affected())
}

impl Sessions for PgUsers {
    async fn credentials(&self, email: &str) -> Result<Option<LoginRecord>> {
        let row = sqlx::query_as::<_, LoginRow>(&format!(
            "{ACCOUNT},u.password_hash FROM identity.users u WHERE lower(u.email)=lower($1)"
        ))
        .bind(email)
        .fetch_optional(&self.0)
        .await?;
        row.map(|r| {
            Ok(LoginRecord {
                account: r.account.try_into()?,
                hash: PasswordHash::new(r.password_hash).ok_or(PersistenceError::Internal)?,
            })
        })
        .transpose()
    }

    async fn start(
        &self,
        record: LoginRecord,
        upgrade: Option<PasswordHash>,
        digest: [u8; 32],
        ttl: u32,
        limit: u32,
    ) -> Result<Session> {
        let id = record.account.user.id();
        let mut tx = self.0.begin().await?;
        // Never issue a session from a verifier read before a concurrent password change.
        sqlx::query("SELECT id FROM identity.users WHERE id=$1 AND password_hash=$2 AND status='active' FOR UPDATE")
            .bind(id).bind(record.hash.0).fetch_one(&mut *tx).await?;
        if let Some(hash) = upgrade {
            sqlx::query("UPDATE identity.users SET password_hash=$2,updated_at=clock_timestamp() WHERE id=$1")
                .bind(id).bind(hash.0).execute(&mut *tx).await?;
        }
        let evicted = sqlx::query(
            "UPDATE identity.sessions SET revoked_at=statement_timestamp()
            WHERE id IN (SELECT id FROM identity.sessions WHERE user_id=$1 AND revoked_at IS NULL
            AND expires_at>statement_timestamp() ORDER BY created_at DESC,id DESC OFFSET $2)",
        )
        .bind(id)
        .bind(i64::from(limit) - 1)
        .execute(&mut *tx)
        .await?
        .rows_affected();
        let session = sqlx::query_as::<_, SessionRow>(
            "INSERT INTO identity.sessions(user_id,token_hash,created_at,expires_at)
            VALUES($1,$2,statement_timestamp(),statement_timestamp()+make_interval(secs=>$3))
            RETURNING id AS session_id,created_at,expires_at,last_used_at,revoked_at",
        )
        .bind(id)
        .bind(digest.as_slice())
        .bind(f64::from(ttl))
        .fetch_one(&mut *tx)
        .await?;
        tx.commit().await?;
        if evicted > 0 {
            tracing::info!(user=%id,evicted,"session limit revocation");
        }
        Ok(session.into())
    }

    async fn authenticate(&self, digest: [u8; 32], activity: u32) -> Result<Option<Principal>> {
        let row=sqlx::query_as::<_,AuthRow>(&format!("{ACCOUNT},s.id AS session_id,s.created_at,s.expires_at,s.last_used_at,s.revoked_at,
            statement_timestamp() AS checked_at FROM identity.sessions s JOIN identity.users u ON u.id=s.user_id WHERE s.token_hash=$1"))
            .bind(digest.as_slice()).fetch_optional(&self.0).await?;
        let Some(row) = row else { return Ok(None) };
        let account: Account = row.account.try_into()?;
        let session: Session = row.session.into();
        if !account.allows(Permission::ReadAccount(account.user.id()))
            || !session.active_at(row.checked_at)
        {
            return Ok(None);
        }
        let cutoff = row.checked_at - chrono::Duration::seconds(activity.into());
        if session.last_used_at.unwrap_or(session.created_at) <= cutoff {
            sqlx::query("UPDATE identity.sessions SET last_used_at=statement_timestamp() WHERE id=$1
                AND revoked_at IS NULL AND expires_at>statement_timestamp() AND coalesce(last_used_at,created_at)<=$2")
                .bind(session.id).bind(cutoff).execute(&self.0).await?;
        }
        Ok(Some(Principal {
            account,
            session: session.id,
        }))
    }

    async fn sessions(&self, owner: Uuid) -> Result<Vec<Session>> {
        Ok(sqlx::query_as::<_,SessionRow>("SELECT id AS session_id,created_at,expires_at,last_used_at,revoked_at
            FROM identity.sessions WHERE user_id=$1 AND revoked_at IS NULL AND expires_at>statement_timestamp()
            ORDER BY created_at DESC,id")
            .bind(owner).fetch_all(&self.0).await?.into_iter().map(Into::into).collect())
    }

    async fn revoke(&self, actor: &Principal, which: Revocation) -> Result<u64> {
        let mut tx = self.0.begin().await?;
        lock_actor(&mut tx, actor, None, Permission::ManageSessions(actor.id())).await?;
        let count = match which {
            Revocation::Others => revoke_all(&mut tx, actor.id(), Some(actor.session_id())).await?,
            Revocation::Selected(id) => {
                sqlx::query("UPDATE identity.sessions SET revoked_at=statement_timestamp()
                    WHERE id=$1 AND user_id=$2 AND revoked_at IS NULL AND expires_at>statement_timestamp() RETURNING id")
                    .bind(id).bind(actor.id()).fetch_one(&mut *tx).await?;
                1
            }
        };
        tx.commit().await?;
        Ok(count)
    }

    async fn cleanup(&self) -> Result<u64> {
        let sessions=sqlx::query("DELETE FROM identity.sessions WHERE id IN
            (SELECT id FROM identity.sessions WHERE expires_at<=statement_timestamp() ORDER BY expires_at LIMIT 10000 FOR UPDATE SKIP LOCKED)")
            .execute(&self.0).await?;
        let resets=sqlx::query("DELETE FROM identity.password_reset_tokens WHERE id IN
            (SELECT id FROM identity.password_reset_tokens WHERE expires_at<=statement_timestamp() ORDER BY expires_at LIMIT 10000 FOR UPDATE SKIP LOCKED)")
            .execute(&self.0).await?;
        Ok(sessions.rows_affected() + resets.rows_affected())
    }
}

/// All authenticated writers take user locks first, in UUID order, then read
/// the latest grants and session in a new READ COMMITTED statement.
pub(crate) async fn lock_actor(
    conn: &mut PgConnection,
    actor: &Principal,
    target: Option<Uuid>,
    required: Permission,
) -> Result<()> {
    sqlx::query("SELECT id FROM identity.users WHERE id IN ($1,$2) ORDER BY id FOR UPDATE")
        .bind(actor.id())
        .bind(target)
        .fetch_all(&mut *conn)
        .await?;
    let account: Account = sqlx::query_as::<_, AccountRow>(&format!(
        "{ACCOUNT}
        FROM identity.users u JOIN identity.sessions s ON s.user_id=u.id
        WHERE u.id=$1 AND s.id=$2 AND s.revoked_at IS NULL AND s.expires_at>statement_timestamp()"
    ))
    .bind(actor.id())
    .bind(actor.session_id())
    .fetch_one(conn)
    .await?
    .try_into()?;
    if !account.allows(required) {
        return Err(PersistenceError::NotFound);
    }
    Ok(())
}
