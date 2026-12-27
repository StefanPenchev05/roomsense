use std::{
    sync::{Arc, atomic::AtomicU64},
    time::Instant,
};

#[derive(Clone)]
pub struct AppState {
    pub app_name: Arc<str>,
    pub started_at: Instant,
    pub request_count: Arc<AtomicU64>,
}
