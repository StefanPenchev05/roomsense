use axum::{Json, Router, extract::State, routing::get};
use serde::Serialize;

use crate::{
    api::error::{ApiError, method_not_allowed_fallback, not_found_fallback},
    state::AppState,
};

#[derive(Serialize)]
pub struct HealthResponse {
    status: &'static str,
}

pub fn health_router() -> Router<AppState> {
    Router::new()
        .route("/live", get(health_handler))
        .route("/ready", get(readiness))
        .fallback(not_found_fallback)
        .method_not_allowed_fallback(method_not_allowed_fallback)
}

async fn health_handler() -> Json<HealthResponse> {
    Json(HealthResponse { status: "ok" })
}

async fn readiness(State(state): State<AppState>) -> Result<Json<HealthResponse>, ApiError> {
    state.ready().await.map_err(ApiError::service_unavailable)?;
    Ok(Json(HealthResponse { status: "ok" }))
}
