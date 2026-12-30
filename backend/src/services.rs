//! Composition root. Only this module chooses concrete adapters for domain operations.
use crate::domains::{
    decision::{application::Recommendations, postgres::PgRecommendations},
    devices::{application::Placements, postgres::PgAssignments},
    identity::{application::Accounts, postgres::PgUsers},
    preferences::{application::Profiles, postgres::PgProfiles},
    telemetry::{application::Telemetry, postgres::PgMeasurements},
};
use sqlx::PgPool;

pub struct Services {
    pub recommendations: Recommendations<PgRecommendations>,
    pub telemetry: Telemetry<PgMeasurements>,
    pub room_readings: PgMeasurements,
    pub accounts: Accounts<PgUsers>,
    pub placements: Placements<PgAssignments>,
    pub profiles: Profiles<PgProfiles>,
}

impl Services {
    pub(crate) fn new(pool: &PgPool) -> Self {
        Self {
            recommendations: Recommendations(PgRecommendations(pool.clone())),
            telemetry: Telemetry(PgMeasurements(pool.clone())),
            room_readings: PgMeasurements(pool.clone()),
            accounts: Accounts(PgUsers(pool.clone())),
            placements: Placements(PgAssignments(pool.clone())),
            profiles: Profiles(PgProfiles(pool.clone())),
        }
    }
}
