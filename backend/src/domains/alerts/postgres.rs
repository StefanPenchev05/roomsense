use super::{OpenAlerts, OpenIncident, Severity};
use crate::application::{PersistenceError, Result};
use chrono::{DateTime, Utc};
use sqlx::PgPool;
use uuid::Uuid;

pub struct PgAlerts(pub(crate) PgPool);

#[derive(sqlx::FromRow)]
struct AlertRow {
    id: Uuid,
    severity: String,
    created_at: DateTime<Utc>,
    acknowledged: bool,
}

impl TryFrom<AlertRow> for OpenIncident {
    type Error = PersistenceError;

    fn try_from(row: AlertRow) -> Result<Self> {
        let severity = match row.severity.as_str() {
            "info" => Severity::Info,
            "warning" => Severity::Warning,
            "critical" => Severity::Critical,
            _ => return Err(PersistenceError::Internal),
        };
        Ok(Self {
            id: row.id,
            severity,
            opened_at: row.created_at,
            acknowledged_by_user: row.acknowledged,
        })
    }
}

impl OpenAlerts for PgAlerts {
    async fn for_room(&self, room: Uuid, user: Uuid) -> Result<Vec<OpenIncident>> {
        sqlx::query_as::<_, AlertRow>(
            "SELECT a.id,v.severity,a.created_at,ack.user_id IS NOT NULL AS acknowledged
             FROM alerts.alerts a
             JOIN alerts.rule_versions v ON v.rule_id=a.rule_id AND v.version=a.rule_version
             LEFT JOIN alerts.acknowledgements ack ON ack.alert_id=a.id AND ack.user_id=$2
             WHERE a.room_id=$1 AND a.resolved_at IS NULL ORDER BY a.created_at DESC,a.id",
        )
        .bind(room)
        .bind(user)
        .fetch_all(&self.0)
        .await?
        .into_iter()
        .map(TryInto::try_into)
        .collect()
    }
}
