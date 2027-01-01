use super::{application::AssignmentRepository, domain::Assignment};
use crate::application::{PersistenceError, Result};
use chrono::{DateTime, Utc};
use sqlx::PgPool;
use uuid::Uuid;

pub struct PgAssignments(pub(crate) PgPool);

#[derive(sqlx::FromRow)]
struct AssignmentRow {
    id: Uuid,
    device_id: Uuid,
    room_id: Uuid,
    assigned_from: DateTime<Utc>,
    assigned_until: Option<DateTime<Utc>>,
}

impl TryFrom<AssignmentRow> for Assignment {
    type Error = PersistenceError;
    fn try_from(row: AssignmentRow) -> Result<Self> {
        Self::restore(
            row.id,
            row.device_id,
            row.room_id,
            row.assigned_from,
            row.assigned_until,
        )
        .ok_or(PersistenceError::Internal)
    }
}

impl AssignmentRepository for PgAssignments {
    async fn current(&self, device: Uuid) -> Result<Assignment> {
        sqlx::query_as::<_, AssignmentRow>(
            "SELECT id, device_id, room_id, assigned_from, assigned_until
             FROM devices.device_assignments WHERE device_id=$1 AND assigned_until IS NULL",
        )
        .bind(device)
        .fetch_one(&self.0)
        .await?
        .try_into()
    }

    async fn replace(
        &self,
        current: &Assignment,
        destination: Uuid,
        at: DateTime<Utc>,
    ) -> Result<Assignment> {
        let mut tx = self.0.begin().await?;
        // The conditional update locks the old deployment and detects stale callers.
        let closed = sqlx::query(
            "UPDATE devices.device_assignments SET assigned_until=$3
             WHERE id=$1 AND device_id=$2 AND assigned_until IS NULL",
        )
        .bind(current.id())
        .bind(current.device())
        .bind(at)
        .execute(&mut *tx)
        .await?;
        if closed.rows_affected() != 1 {
            return Err(PersistenceError::Conflict);
        }
        let next = sqlx::query_as::<_, AssignmentRow>(
            "INSERT INTO devices.device_assignments (device_id,room_id,assigned_from)
             SELECT $1, id, $3 FROM rooms.rooms WHERE id=$2 AND archived_at IS NULL FOR SHARE
             RETURNING id, device_id, room_id, assigned_from, assigned_until",
        )
        .bind(current.device())
        .bind(destination)
        .bind(at)
        .fetch_optional(&mut *tx)
        .await?
        .ok_or(PersistenceError::InvalidReference)?
        .try_into()?;
        tx.commit().await?;
        Ok(next)
    }
}

use super::{
    application::CredentialRepository,
    domain::{Credential, DevicePrincipal},
};
use crate::domains::identity::{
    domain::{Permission, Principal},
    postgres::lock_actor,
};
use sqlx::PgConnection;
pub struct PgCredentials(pub(crate) PgPool);

#[derive(sqlx::FromRow)]
struct CredentialRow {
    id: Uuid,
    created_at: DateTime<Utc>,
    expires_at: Option<DateTime<Utc>>,
    revoked_at: Option<DateTime<Utc>>,
}

impl From<CredentialRow> for Credential {
    fn from(row: CredentialRow) -> Self {
        Self {
            id: row.id,
            created_at: row.created_at,
            expires_at: row.expires_at,
            revoked_at: row.revoked_at,
        }
    }
}

#[derive(sqlx::FromRow)]
struct DeviceRow {
    #[sqlx(flatten)]
    credential: CredentialRow,
    device_id: Uuid,
    serial_number: String,
    checked_at: DateTime<Utc>,
}

async fn lock_device(conn: &mut PgConnection, device: Uuid) -> Result<()> {
    sqlx::query("SELECT id FROM devices.devices WHERE id=$1 AND status='active' FOR UPDATE")
        .bind(device)
        .fetch_one(conn)
        .await?;
    Ok(())
}

async fn invalidate(conn: &mut PgConnection, device: Uuid) -> Result<()> {
    sqlx::query("UPDATE devices.device_credentials SET revoked_at=clock_timestamp() WHERE device_id=$1 AND revoked_at IS NULL")
        .bind(device).execute(conn).await?;
    Ok(())
}

impl CredentialRepository for PgCredentials {
    async fn lookup(&self, digest: [u8; 32]) -> Result<Option<DevicePrincipal>> {
        let row=sqlx::query_as::<_,DeviceRow>("SELECT c.id,c.device_id,c.created_at,c.expires_at,c.revoked_at,d.serial_number,statement_timestamp() AS checked_at
            FROM devices.device_credentials c JOIN devices.devices d ON d.id=c.device_id
            WHERE credential_hash=$1 AND d.status='active' AND d.deactivated_at IS NULL")
            .bind(digest.as_slice()).fetch_optional(&self.0).await?;
        Ok(row.and_then(|r| {
            Credential::from(r.credential)
                .active_at(r.checked_at)
                .then_some(DevicePrincipal {
                    id: r.device_id,
                    serial: r.serial_number,
                })
        }))
    }
    async fn list(&self, device: Uuid) -> Result<Vec<Credential>> {
        Ok(sqlx::query_as::<_, CredentialRow>(
            "SELECT id,created_at,expires_at,revoked_at FROM devices.device_credentials
            WHERE device_id=$1 ORDER BY created_at DESC,id LIMIT 100",
        )
        .bind(device)
        .fetch_all(&self.0)
        .await?
        .into_iter()
        .map(Into::into)
        .collect())
    }

    async fn rotate(
        &self,
        actor: &Principal,
        device: Uuid,
        digest: [u8; 32],
        ttl: Option<u32>,
    ) -> Result<Credential> {
        let mut tx = self.0.begin().await?;
        lock_actor(&mut tx, actor, None, Permission::ManageCredentials).await?;
        lock_device(&mut tx, device).await?;
        invalidate(&mut tx, device).await?;
        let row=sqlx::query_as::<_,CredentialRow>("INSERT INTO devices.device_credentials(device_id, credential_hash, created_at,expires_at)
            VALUES($1,$2,statement_timestamp(),statement_timestamp()+make_interval(secs=>$3))
            RETURNING id,created_at,expires_at,revoked_at")
            .bind(device).bind(digest.as_slice()).bind(ttl.map(f64::from)).fetch_one(&mut *tx).await?;
        tx.commit().await?;
        Ok(row.into())
    }

    async fn revoke(&self, actor: &Principal, device: Uuid, id: Uuid) -> Result<()> {
        let mut tx = self.0.begin().await?;
        lock_actor(&mut tx, actor, None, Permission::ManageCredentials).await?;
        lock_device(&mut tx, device).await?;
        sqlx::query(
            "UPDATE devices.device_credentials SET revoked_at=clock_timestamp()
            WHERE device_id=$1 AND id=$2 AND revoked_at IS NULL RETURNING id",
        )
        .bind(device)
        .bind(id)
        .fetch_one(&mut *tx)
        .await?;
        tx.commit().await?;
        Ok(())
    }

    async fn deactivate(&self, actor: &Principal, device: Uuid) -> Result<()> {
        let mut tx = self.0.begin().await?;
        lock_actor(&mut tx, actor, None, Permission::ManageDevices).await?;
        lock_device(&mut tx, device).await?;
        sqlx::query("UPDATE devices.devices SET status='inactive',deactivated_at=clock_timestamp() WHERE id=$1")
            .bind(device).execute(&mut *tx).await?;
        invalidate(&mut tx, device).await?;
        tx.commit().await?;
        Ok(())
    }
}
