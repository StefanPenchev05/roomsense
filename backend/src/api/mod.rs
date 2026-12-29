use axum::Router;

use crate::{
    api::{error::not_found_fallback, health::health_router},
    state::AppState,
};

pub mod health;

pub fn routes() -> Router<AppState> {
    Router::new()
        .nest("/health", health_router())
        .fallback(not_found_fallback)
}
pub mod error;
