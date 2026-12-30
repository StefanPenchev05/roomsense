mod errors;
mod migrations;

pub use errors::translate;

use sqlx::{
    ConnectOptions, PgPool,
    postgres::{PgConnectOptions, PgPoolOptions},
};
use std::{
    sync::atomic::{AtomicU64, Ordering},
    time::{Duration, Instant},
};

use crate::{
    application::{PersistenceError, Result},
    config::{ConfigError, DatabaseConfig},
};

/// One owner per process. A PgPool clone references the same connection budget.
pub struct Database {
    pool: PgPool,
    probe_timeout: Duration,
    probes: AtomicU64,
    failures: AtomicU64,
}

#[derive(Debug)]
pub struct PoolMetrics {
    pub connections: u32,
    pub idle: usize,
    pub max_connections: u32,
    pub probes: u64,
    pub failed_probes: u64,
}

impl Database {
    pub fn open(config: &DatabaseConfig) -> std::result::Result<Self, ConfigError> {
        let options = config
            .url
            .parse::<PgConnectOptions>()
            .map_err(|_| ConfigError::Database("ROOMSENSE_DATABASE_URL"))?
            .application_name("roomsense-backend")
            .options([
                ("timezone", "UTC"),
                ("statement_timeout", "15000"),
                ("lock_timeout", "5000"),
            ])
            .disable_statement_logging();
        let pool = PgPoolOptions::new()
            .min_connections(config.min_connections)
            .max_connections(config.max_connections)
            .acquire_timeout(config.acquire_timeout)
            .idle_timeout(config.idle_timeout)
            .max_lifetime(config.max_lifetime)
            .test_before_acquire(true)
            .connect_lazy_with(options);
        Ok(Self {
            pool,
            probe_timeout: config.acquire_timeout,
            probes: AtomicU64::new(0),
            failures: AtomicU64::new(0),
        })
    }

    pub fn pool(&self) -> &PgPool {
        &self.pool
    }

    pub fn metrics(&self) -> PoolMetrics {
        PoolMetrics {
            connections: self.pool.size(),
            idle: self.pool.num_idle(),
            max_connections: self.pool.options().get_max_connections(),
            probes: self.probes.load(Ordering::Relaxed),
            failed_probes: self.failures.load(Ordering::Relaxed),
        }
    }

    pub async fn check(&self) -> Result<()> {
        self.probes.fetch_add(1, Ordering::Relaxed);
        let start = Instant::now();
        let result = tokio::time::timeout(self.probe_timeout, async {
            let mut conn = self.pool.acquire().await.map_err(translate)?;
            migrations::check(&mut conn).await
        })
        .await
        .unwrap_or(Err(PersistenceError::Unavailable));
        if result.is_err() {
            self.failures.fetch_add(1, Ordering::Relaxed);
        }
        let metrics = self.metrics();
        tracing::info!(
            ready = result.is_ok(),
            elapsed_ms = start.elapsed().as_millis() as u64,
            connections = metrics.connections,
            idle = metrics.idle,
            limit = metrics.max_connections,
            probes = metrics.probes,
            failed_probes = metrics.failed_probes,
            "PostgreSQL probe"
        );
        result
    }

    pub async fn close(&self) {
        self.pool.close().await;
        tracing::info!("PostgreSQL pool closed");
    }
}
