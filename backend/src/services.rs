//! Composition root. Only this module chooses concrete adapters for domain operations.
use crate::domains::{
    devices::{application::Placements, postgres::PgAssignments},
    identity::{application::Accounts, postgres::PgUsers},
    preferences::{application::Profiles, postgres::PgProfiles},
};
use sqlx::PgPool;

pub struct Services {
    pub accounts: Accounts<PgUsers>,
    pub placements: Placements<PgAssignments>,
    pub profiles: Profiles<PgProfiles>,
}

impl Services {
    pub(crate) fn new(pool: &PgPool) -> Self {
        Self {
            accounts: Accounts(PgUsers(pool.clone())),
            placements: Placements(PgAssignments(pool.clone())),
            profiles: Profiles(PgProfiles(pool.clone())),
        }
    }
}
