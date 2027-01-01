use std::{
    sync::{Arc, atomic::AtomicU64},
    time::Instant,
};

use crate::{
    application::{PersistenceError, Result},
    config::{AppConfig, ConfigError},
    infrastructure::database::Database,
    services::Services,
};
use tokio_util::sync::CancellationToken;

#[derive(Clone)]
pub struct AppState {
    pub config: Arc<AppConfig>,
    pub started_at: Instant,
    pub request_count: Arc<AtomicU64>,
    pub shutdown_token: CancellationToken,
    database: Option<Arc<Database>>,
    services: Option<Arc<Services>>,
}

impl AppState {
    pub fn new(
        config: Arc<AppConfig>,
        shutdown_token: CancellationToken,
    ) -> std::result::Result<Self, ConfigError> {
        let database = config
            .database()
            .map(Database::open)
            .transpose()?
            .map(Arc::new);
        Ok(Self {
            config: config.clone(),
            started_at: Instant::now(),
            request_count: Arc::new(AtomicU64::new(0)),
            shutdown_token,
            services: database
                .as_ref()
                .map(|db| Arc::new(Services::new(db.pool(), &config))),
            database,
        })
    }

    pub fn services(&self) -> Result<&Services> {
        self.services
            .as_deref()
            .ok_or(PersistenceError::Unavailable)
    }

    pub async fn ready(&self) -> Result<()> {
        let database = self
            .database
            .as_ref()
            .ok_or(PersistenceError::Unavailable)?;
        tokio::select! {
            biased;
            _ = self.shutdown_token.cancelled() => Err(PersistenceError::Unavailable),
            result = database.check() => result,
        }
    }

    pub async fn close(&self) {
        if let Some(db) = &self.database {
            db.close().await;
        }
    }
}
