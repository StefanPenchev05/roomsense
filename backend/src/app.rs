use axum::extract::State;
use axum::middleware::from_fn_with_state;
use axum::{Router, routing::get};

use crate::api;
use crate::middleware::request_logging::request_logging;
use crate::state::AppState;

pub fn build_router(app_state: AppState) -> Router {
    Router::new()
        .route("/", get(root))
        .nest("/api/v1", api::routes())
        .layer(from_fn_with_state(app_state.clone(), request_logging))
        .with_state(app_state)
}

async fn root(State(state): State<AppState>) -> String {
    state.config.app_name().to_owned()
}
