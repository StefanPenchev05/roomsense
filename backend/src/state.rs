use std::{
    sync::{Arc, atomic::AtomicU64},
    time::Instant,
};

use crate::config::AppConfig;
use tokio_util::sync::CancellationToken;

#[derive(Clone)]
pub struct AppState {
    pub config: Arc<AppConfig>,
    pub started_at: Instant,
    pub request_count: Arc<AtomicU64>,
    pub shutdown_token: CancellationToken,
}
