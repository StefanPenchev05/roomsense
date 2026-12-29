use axum::Router;

use crate::{api::health::health_router, state::AppState};

pub mod health;

pub fn routes() -> Router<AppState> {
    Router::new().nest("/health", health_router())
}
pub mod error;
