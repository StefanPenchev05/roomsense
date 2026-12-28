use std::{
    sync::{Arc, atomic::AtomicU64},
    time::Instant,
};

use axum::Router;
use roomsense_backned::{app::build_router, config::AppConfig, state::AppState};

pub fn test_app() -> (Router, Arc<AtomicU64>) {
    let config = Arc::new(
        AppConfig::from_values("RoomSense", "test", "127.0.0.1", "5000", "info", "pretty")
            .expect("valid test app config"),
    );
    let request_count = Arc::new(AtomicU64::new(0));

    let state = AppState {
        config,
        started_at: Instant::now(),
        request_count: Arc::clone(&request_count),
    };

    (build_router(state), request_count)
}
