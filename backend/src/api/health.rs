use axum::{Json, Router, routing::get};
use serde::Serialize;

use crate::{
    api::error::{method_not_allowed_fallback, not_found_fallback},
    state::AppState,
};

#[derive(Serialize)]
pub struct HealthResponse {
    status: &'static str,
}

pub fn health_router() -> Router<AppState> {
    Router::new()
        .route("/live", get(health_handler))
        .fallback(not_found_fallback)
        .method_not_allowed_fallback(method_not_allowed_fallback)
}

async fn health_handler() -> Json<HealthResponse> {
    Json(HealthResponse { status: "ok" })
}
