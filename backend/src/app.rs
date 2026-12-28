use axum::extract::State;
use axum::{Router, routing::get};

use crate::api;
use crate::middleware::request_logging::with_request_logging;
use crate::state::AppState;

pub fn build_router(app_state: AppState) -> Router {
    let request_count = app_state.request_count.clone();

    let app = Router::new()
        .route("/", get(root))
        .nest("/api/v1", api::routes())
        .with_state(app_state);

    with_request_logging(app, request_count)
}

async fn root(State(state): State<AppState>) -> String {
    state.config.app_name().to_owned()
}
