use super::{
    application::ProfileRepository,
    domain::{ProfileName, Selection},
};
use crate::application::{PersistenceError, Result};
use sqlx::PgPool;
use uuid::Uuid;

pub struct PgProfiles(pub(crate) PgPool);

impl ProfileRepository for PgProfiles {
    async fn update(
        &self,
        owner: Uuid,
        profile: Uuid,
        name: Option<ProfileName>,
        selection: Selection,
    ) -> Result<()> {
        let mut tx = self.0.begin().await?;
        // Lock this owner's live profiles in the same order for concurrent switches.
        let ids: Vec<Uuid> = sqlx::query_scalar(
            "SELECT id FROM preferences.profiles WHERE user_id=$1 AND archived_at IS NULL ORDER BY id FOR UPDATE"
        ).bind(owner).fetch_all(&mut *tx).await?;
        if !ids.contains(&profile) {
            return Err(PersistenceError::NotFound);
        }
        let active = matches!(selection, Selection::Active | Selection::Both);
        let default = matches!(selection, Selection::Default | Selection::Both);
        sqlx::query(
            "UPDATE preferences.profiles
             SET is_active=is_active AND NOT $3, is_default=is_default AND NOT $4
             WHERE user_id=$1 AND id<>$2 AND archived_at IS NULL
               AND ((is_active AND $3) OR (is_default AND $4))",
        )
        .bind(owner)
        .bind(profile)
        .bind(active)
        .bind(default)
        .execute(&mut *tx)
        .await?;
        sqlx::query(
            "UPDATE preferences.profiles SET name=coalesce($3,name),
              is_active=is_active OR $4, is_default=is_default OR $5
             WHERE user_id=$1 AND id=$2 AND archived_at IS NULL",
        )
        .bind(owner)
        .bind(profile)
        .bind(name.map(|n| n.0))
        .bind(active)
        .bind(default)
        .execute(&mut *tx)
        .await?;
        tx.commit().await?;
        Ok(())
    }
}
