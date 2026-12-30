use std::sync::{Arc, atomic::AtomicU64};

use axum::Router;
use roomsense_backend::{app::build_router, config::AppConfig, state::AppState};
use tokio_util::sync::CancellationToken;

pub fn test_app() -> (Router, Arc<AtomicU64>) {
    let config = Arc::new(
        AppConfig::from_values("RoomSense", "test", "127.0.0.1", "5000", "info", "pretty")
            .expect("valid test app config"),
    );
    let state = AppState::new(config, CancellationToken::new()).expect("test state");
    let request_count = state.request_count.clone();

    (build_router(state), request_count)
}
