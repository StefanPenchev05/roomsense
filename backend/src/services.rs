//! Composition root. Only this module chooses concrete adapters for domain operations.
use crate::domains::{
    alerts::postgres::PgAlerts,
    availability::postgres::PgCalendars,
    decision::{application::Recommendations, postgres::PgRecommendations},
    devices::{
        application::{DeviceAccess, Placements},
        postgres::{PgAssignments, PgCredentials},
    },
    identity::{application::Accounts, postgres::PgUsers},
    preferences::{application::Profiles, postgres::PgProfiles},
    rooms::postgres::PgRooms,
    telemetry::{application::Telemetry, postgres::PgMeasurements},
};
use crate::infrastructure::email::{Mail, TestInbox};
use crate::{
    budget::Budget,
    config::{AppConfig, Environment},
    domains::identity::{application::Identity, domain::Status},
    infrastructure::security::{ArgonPasswords, OpaqueTokens},
};
use sqlx::PgPool;
use std::sync::Arc;

pub struct Services {
    pub calendars: PgCalendars,
    pub alerts: PgAlerts,
    pub rooms: PgRooms,
    pub recommendations: Recommendations<PgRecommendations>,
    pub telemetry: Telemetry<PgMeasurements>,
    pub room_readings: PgMeasurements,
    pub identity: Identity<PgUsers, ArgonPasswords, OpaqueTokens, Mail>,
    pub test_inbox: Option<Arc<TestInbox>>,
    pub accounts: Accounts<PgUsers>,
    pub devices: DeviceAccess<PgCredentials, OpaqueTokens>,
    pub placements: Placements<PgAssignments>,
    pub profiles: Profiles<PgProfiles>,
}

impl Services {
    pub(crate) fn new(pool: &PgPool, config: &AppConfig) -> Self {
        let policy = config.auth();
        let test_inbox =
            (config.environment() == Environment::Test).then(|| Arc::new(TestInbox::default()));
        let mail = match &test_inbox {
            Some(inbox) => Mail::Test(inbox.clone()),
            #[cfg(unix)]
            None if config.environment() == Environment::Development
                && policy.reset_page.is_some() =>
            {
                Mail::Development
            }
            None => Mail::Disabled,
        };
        Self {
            test_inbox,
            calendars: PgCalendars(pool.clone()),
            alerts: PgAlerts(pool.clone()),
            rooms: PgRooms(pool.clone()),
            recommendations: Recommendations(PgRecommendations(pool.clone())),
            telemetry: Telemetry(PgMeasurements(pool.clone())),
            room_readings: PgMeasurements(pool.clone()),
            identity: Identity {
                mail,
                forgot: Budget::new(policy.reset_limit, 30),
                reset: Budget::new(policy.reset_limit, 30),
                repo: PgUsers(pool.clone()),
                passwords: ArgonPasswords::new(policy.cost),
                tokens: OpaqueTokens,
                initial: if config.environment() == Environment::Production {
                    Status::Pending
                } else {
                    Status::Active
                },
                policy: policy.clone(),
                login: Budget::new(policy.login_limit, 120),
                signup: Budget::new(3, 30),
            },
            accounts: Accounts(PgUsers(pool.clone())),
            devices: DeviceAccess {
                repo: PgCredentials(pool.clone()),
                tokens: OpaqueTokens,
                attempts: Budget::new(policy.device_limit, 3600),
            },
            placements: Placements(PgAssignments(pool.clone())),
            profiles: Profiles(PgProfiles(pool.clone())),
        }
    }
}
