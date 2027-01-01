use super::{
    sessions::{ACCOUNT, AccountRow, lock_actor, revoke_all},
    *,
};
use crate::domains::identity::{
    application::{AdminChange, Management, Recovery},
    domain::{Account, Permission, Principal},
};
use sqlx::PgConnection;

pub(super) async fn invalidate_links(conn: &mut PgConnection, id: Uuid) -> Result<()> {
    sqlx::query("DELETE FROM identity.password_reset_tokens WHERE user_id=$1 AND used_at IS NULL")
        .bind(id)
        .execute(conn)
        .await?;
    Ok(())
}

impl Management for PgUsers {
    async fn rename(&self, actor: &Principal, first: String, last: String) -> Result<()> {
        let mut tx = self.0.begin().await?;
        lock_actor(&mut tx, actor, None, Permission::EditAccount(actor.id())).await?;
        sqlx::query("UPDATE identity.users SET first_name=$2,last_name=$3,updated_at=clock_timestamp() WHERE id=$1")
            .bind(actor.id()).bind(first).bind(last).execute(&mut *tx).await?;
        tx.commit().await?;
        Ok(())
    }

    async fn change(
        &self,
        actor: &Principal,
        expected: PasswordHash,
        hash: PasswordHash,
    ) -> Result<()> {
        let mut tx = self.0.begin().await?;
        lock_actor(&mut tx, actor, None, Permission::EditAccount(actor.id())).await?;
        sqlx::query(
            "UPDATE identity.users SET password_hash=$2,updated_at=clock_timestamp()
            WHERE id=$1 AND password_hash=$3 RETURNING id",
        )
        .bind(actor.id())
        .bind(hash.0)
        .bind(expected.0)
        .fetch_one(&mut *tx)
        .await?;
        invalidate_links(&mut tx, actor.id()).await?;
        revoke_all(&mut tx, actor.id(), Some(actor.session_id())).await?;
        tx.commit().await?;
        Ok(())
    }

    async fn directory(&self, after: Option<Uuid>, only: Option<Uuid>) -> Result<Vec<Account>> {
        sqlx::query_as::<_,AccountRow>(&format!("{ACCOUNT} FROM identity.users u
            WHERE ($1::uuid IS NULL OR u.id>$1) AND ($2::uuid IS NULL OR u.id=$2) ORDER BY u.id LIMIT 50"))
            .bind(after).bind(only).fetch_all(&self.0).await?.into_iter().map(TryInto::try_into).collect()
    }

    async fn administer(&self, actor: &Principal, target: Uuid, change: AdminChange) -> Result<()> {
        let mut tx = self.0.begin().await?;
        lock_actor(&mut tx, actor, Some(target), change.permission()).await?;
        match change {
            AdminChange::Active(enabled) => {
                let status = if enabled {
                    Status::Active
                } else {
                    Status::Disabled
                };
                sqlx::query("UPDATE identity.users SET status=$2,updated_at=clock_timestamp() WHERE id=$1 RETURNING id")
                    .bind(target).bind(status.key()).fetch_one(&mut *tx).await?;
                if !enabled {
                    invalidate_links(&mut tx, target).await?;
                    revoke_all(&mut tx, target, None).await?;
                }
            }
            AdminChange::Role(role) => {
                sqlx::query("DELETE FROM identity.user_roles WHERE user_id=$1")
                    .bind(target)
                    .execute(&mut *tx)
                    .await?;
                sqlx::query(
                    "INSERT INTO identity.user_roles(user_id,role_id)
                    SELECT u.id,r.id FROM identity.users u CROSS JOIN identity.roles r
                    WHERE u.id=$1 AND r.name=$2 RETURNING user_id",
                )
                .bind(target)
                .bind(role.key())
                .fetch_one(&mut *tx)
                .await?;
            }
        }
        tx.commit().await?;
        Ok(())
    }
}

impl Recovery for PgUsers {
    async fn issue_reset(&self, email: &str, digest: [u8; 32], ttl: u32) -> Result<bool> {
        let mut tx = self.0.begin().await?;
        let owner:Option<Uuid>=sqlx::query_scalar("SELECT id FROM identity.users WHERE lower(email)=lower($1) AND status='active' FOR UPDATE")
            .bind(email).fetch_optional(&mut *tx).await?;
        if let Some(id) = owner {
            sqlx::query("INSERT INTO identity.password_reset_tokens(user_id,token_hash,created_at,expires_at)
                VALUES($1,$2,statement_timestamp(),statement_timestamp()+make_interval(secs=>$3))")
                .bind(id).bind(digest.as_slice()).bind(f64::from(ttl)).execute(&mut *tx).await?;
        }
        tx.commit().await?;
        Ok(owner.is_some())
    }

    async fn claimable(&self, digest: [u8; 32]) -> Result<bool> {
        Ok(sqlx::query_scalar("SELECT EXISTS(SELECT FROM identity.password_reset_tokens t
            JOIN identity.users u ON t.user_id=u.id WHERE t.token_hash=$1 AND t.used_at IS NULL
            AND t.created_at<=statement_timestamp() AND t.expires_at>statement_timestamp() AND u.status='active')")
            .bind(digest.as_slice()).fetch_one(&self.0).await?)
    }
}
