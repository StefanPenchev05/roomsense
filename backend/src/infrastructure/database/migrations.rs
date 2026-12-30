use crate::application::{PersistenceError, Result};
use sqlx::{PgConnection, migrate::Migrator};

use super::translate;

static EXPECTED: Migrator = sqlx::migrate!("./migrations");

/// Read-only check. Migrator::run belongs to the deployment job, never the HTTP process.
pub(super) async fn check(conn: &mut PgConnection) -> Result<()> {
    let history = sqlx::query_as::<_, (i64, Vec<u8>, bool)>(
        "SELECT version, checksum, success FROM public._sqlx_migrations ORDER BY version",
    )
    .fetch_all(&mut *conn)
    .await
    .map_err(translate)?;
    let installed = history.iter().map(|(v, sum, ok)| (*v, sum.as_slice(), *ok));
    let expected = EXPECTED
        .iter()
        .map(|m| (m.version, m.checksum.as_ref(), true));
    if !installed.eq(expected) {
        return Err(PersistenceError::Incompatible);
    }

    let compatible: bool = sqlx::query_scalar(include_str!("readiness.sql"))
        .fetch_one(conn)
        .await
        .map_err(translate)?;
    if compatible {
        Ok(())
    } else {
        Err(PersistenceError::Incompatible)
    }
}
