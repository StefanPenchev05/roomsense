use super::{
    application::UserRepository,
    domain::{AccountDetails, PasswordHash, Status, User},
};
use crate::application::{PersistenceError, Result};
use sqlx::PgPool;
use uuid::Uuid;

pub struct PgUsers(pub(crate) PgPool);

#[derive(sqlx::FromRow)]
struct UserRow {
    id: Uuid,
    email: String,
    first_name: String,
    last_name: String,
    status: String,
}

impl TryFrom<UserRow> for User {
    type Error = PersistenceError;

    fn try_from(row: UserRow) -> Result<Self> {
        let details = AccountDetails::new(row.email, row.first_name, row.last_name)
            .ok_or(PersistenceError::Internal)?;
        let status = match row.status.as_str() {
            "pending" => Status::Pending,
            "active" => Status::Active,
            "disabled" => Status::Disabled,
            _ => return Err(PersistenceError::Internal),
        };
        Ok(User::restore(row.id, details, status))
    }
}

impl UserRepository for PgUsers {
    async fn create_with_role(
        &self,
        details: AccountDetails,
        hash: PasswordHash,
        role: &str,
        status: Status,
    ) -> Result<User> {
        let mut tx = self.0.begin().await?;
        let user: User = sqlx::query_as::<_, UserRow>(
            "INSERT INTO identity.users (email, first_name, last_name, password_hash,status)
             VALUES ($1,$2,$3,$4,$5) RETURNING id,email,first_name,last_name,status",
        )
        .bind(details.email)
        .bind(details.first_name)
        .bind(details.last_name)
        .bind(hash.0)
        .bind(status.key())
        .fetch_one(&mut *tx)
        .await?
        .try_into()?;
        let assigned = sqlx::query(
            "INSERT INTO identity.user_roles (user_id,role_id)
             SELECT $1,id FROM identity.roles WHERE name=$2",
        )
        .bind(user.id())
        .bind(role)
        .execute(&mut *tx)
        .await?;
        if assigned.rows_affected() != 1 {
            tx.rollback().await?;
            return Err(PersistenceError::InvalidReference);
        }
        tx.commit().await?;
        Ok(user)
    }

    async fn by_email(&self, email: &str) -> Result<Option<User>> {
        sqlx::query_as::<_,UserRow>(
            "SELECT id,email,first_name,last_name,status FROM identity.users WHERE lower(email)=lower($1)"
        ).bind(email).fetch_optional(&self.0).await?.map(User::try_from).transpose()
    }

    async fn consume_reset(&self, digest: &[u8], hash: PasswordHash) -> Result<Uuid> {
        let mut tx = self.0.begin().await?;
        // Lock the owner before claiming any link. Two different links for one owner
        // must serialize as well as two claims on the same link.
        let owner: Uuid = sqlx::query_scalar(
            "SELECT u.id FROM identity.users u JOIN identity.password_reset_tokens t
            ON t.user_id=u.id WHERE t.token_hash=$1 AND u.status<>'disabled' FOR UPDATE OF u",
        )
        .bind(digest)
        .fetch_one(&mut *tx)
        .await?;
        let user: Uuid = sqlx::query_scalar(
            "UPDATE identity.password_reset_tokens SET used_at=statement_timestamp()
             WHERE token_hash=$1 AND user_id=$2 AND created_at<=statement_timestamp() AND used_at IS NULL AND expires_at>statement_timestamp()
             RETURNING user_id",
        )
        .bind(digest).bind(owner)
        .fetch_one(&mut *tx)
        .await?;
        sqlx::query(
            "UPDATE identity.users SET password_hash=$2, updated_at=clock_timestamp() WHERE id=$1",
        )
        .bind(user)
        .bind(hash.0)
        .execute(&mut *tx)
        .await?;
        management::invalidate_links(&mut tx, user).await?;
        sessions::revoke_all(&mut tx, user, None).await?;
        tx.commit().await?;
        Ok(user)
    }
}

mod sessions;

mod management;
pub(crate) use sessions::lock_actor;
