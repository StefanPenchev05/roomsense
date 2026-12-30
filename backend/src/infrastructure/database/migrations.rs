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

    // Also catch unsupported servers, read-only standbys and missing physical tables.
    let compatible: bool = sqlx::query_scalar(
        "SELECT current_setting('server_version_num')::integer / 10000 = 17
            AND current_setting('transaction_read_only') = 'off'
            AND NOT EXISTS (
                SELECT FROM unnest($1::text[]) AS required(name)
                WHERE to_regclass(name) IS NULL
            )
            AND EXISTS (
                SELECT FROM pg_inherits
                WHERE inhparent = 'telemetry.measurements'::regclass
                AND inhrelid = to_regclass('telemetry.measurements_' ||
                    to_char(date_trunc('week', now() AT TIME ZONE 'UTC'), 'YYYYMMDD'))
            )",
    )
    .bind(REQUIRED_TABLES)
    .fetch_one(conn)
    .await
    .map_err(translate)?;
    if compatible {
        Ok(())
    } else {
        Err(PersistenceError::Incompatible)
    }
}

const REQUIRED_TABLES: &[&str] = &[
    "identity.users",
    "identity.roles",
    "identity.user_roles",
    "identity.sessions",
    "identity.password_reset_tokens",
    "rooms.buildings",
    "rooms.rooms",
    "rooms.facilities",
    "rooms.room_facilities",
    "devices.devices",
    "devices.device_credentials",
    "devices.device_assignments",
    "devices.device_activity",
    "telemetry.measurement_types",
    "telemetry.ingested_messages",
    "telemetry.measurements",
    "telemetry.latest_measurements",
    "preferences.profiles",
    "preferences.profile_versions",
    "preferences.environmental_targets",
    "preferences.required_facilities",
    "preferences.location_preferences",
    "preferences.schedule_preferences",
    "preferences.ahp_criteria",
    "preferences.ahp_comparisons",
    "decision.comfort_profiles",
    "decision.comfort_profile_versions",
    "decision.comfort_profile_criteria",
    "decision.safety_rule_versions",
    "decision.recommendation_runs",
    "decision.recommendation_room_scores",
    "decision.recommendation_criterion_results",
    "decision.recommendation_input_snapshots",
    "alerts.rules",
    "alerts.rule_versions",
    "alerts.alerts",
    "alerts.acknowledgements",
    "availability.calendar_sources",
    "availability.room_calendars",
    "availability.calendar_events",
    "availability.sync_state",
    "telemetry.measurement_hourly",
    "telemetry.measurement_daily",
];
