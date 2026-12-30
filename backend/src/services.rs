//! Composition root. Only this module chooses concrete adapters for domain operations.
use crate::domains::{
    alerts::postgres::PgAlerts,
    availability::postgres::PgCalendars,
    decision::{application::Recommendations, postgres::PgRecommendations},
    devices::{application::Placements, postgres::PgAssignments},
    identity::{application::Accounts, postgres::PgUsers},
    preferences::{application::Profiles, postgres::PgProfiles},
    rooms::postgres::PgRooms,
    telemetry::{application::Telemetry, postgres::PgMeasurements},
};
use sqlx::PgPool;

pub struct Services {
    pub calendars: PgCalendars,
    pub alerts: PgAlerts,
    pub rooms: PgRooms,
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
            calendars: PgCalendars(pool.clone()),
            alerts: PgAlerts(pool.clone()),
            rooms: PgRooms(pool.clone()),
            recommendations: Recommendations(PgRecommendations(pool.clone())),
            telemetry: Telemetry(PgMeasurements(pool.clone())),
            room_readings: PgMeasurements(pool.clone()),
            accounts: Accounts(PgUsers(pool.clone())),
            placements: Placements(PgAssignments(pool.clone())),
            profiles: Profiles(PgProfiles(pool.clone())),
        }
    }
}
