use axum::Json;
use serde::Serialize;

#[derive(Serialize)]
pub struct HealthResponse {
    status: u16,
}

pub async fn health_handler() -> Json<HealthResponse> {
    Json(HealthResponse { status: 200 })
}
