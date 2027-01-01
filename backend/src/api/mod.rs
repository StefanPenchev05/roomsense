use axum::Router;

use crate::{
    api::{error::not_found_fallback, health::health_router},
    state::AppState,
};

pub mod authentication;
mod dto;
pub mod health;
mod identity;
pub mod openapi;

pub fn routes() -> Router<AppState> {
    Router::new()
        .merge(identity::routes())
        .nest("/health", health_router())
        .fallback(not_found_fallback)
}
pub mod error;
