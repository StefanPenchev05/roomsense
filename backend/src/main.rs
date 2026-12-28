use std::{
    sync::{Arc, atomic::AtomicU64},
    time::Instant,
};

use roomsense_backned::{
    app::build_router, config::AppConfig, observability::init_tracing, state::AppState,
};

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error + Send + Sync>> {
    let config = Arc::new(AppConfig::load()?);
    init_tracing(config.logging())?;
    let address = config.server().socket_address();
    let listener = tokio::net::TcpListener::bind(address).await?;

    let state = AppState {
        config,
        started_at: Instant::now(),
        request_count: Arc::new(AtomicU64::new(0)),
    };

    tracing::info!(
        application = %state.config.app_name(),
        environment = %&state.config.environment(),
        %address,
        "Server is listening"
    );
    axum::serve(listener, build_router(state)).await?;

    Ok(())
}
