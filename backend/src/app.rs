use axum::extract::State;
use axum::{Router, routing::get};

use crate::api;
use crate::middleware::request_logging::request_logging;
use crate::state::AppState;

pub fn build_router(app_state: AppState) -> Router {
    Router::new()
        .route("/", get(root))
        .nest("/api/v1", api::routes())
        .layer(request_logging(app_state.request_count.clone()))
        .with_state(app_state)
}

async fn root(State(state): State<AppState>) -> String {
    state.config.app_name().to_owned()
}
