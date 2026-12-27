use axum::{Router, routing::get};

use crate::api::health::health_handler;

pub fn build_router() -> Router {
    Router::new()
        .route("/", get(root))
        .route("/api/v1/health/live", get(health_handler))
}

async fn root() -> &'static str {
    "RoomSense Backend"
}
