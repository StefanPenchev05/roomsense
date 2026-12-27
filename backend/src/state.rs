use std::{
    sync::{Arc, atomic::AtomicU64},
    time::Instant,
};

use crate::config::AppConfig;

#[derive(Clone)]
pub struct AppState {
    pub config: Arc<AppConfig>,
    pub started_at: Instant,
    pub request_count: Arc<AtomicU64>,
}
