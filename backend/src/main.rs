use std::{
    process::ExitCode,
    sync::{Arc, atomic::AtomicU64},
    time::Instant,
};

use roomsense_backend::{
    app::build_router, config::AppConfig, observability::init_tracing, state::AppState,
};

#[tokio::main]
async fn main() -> ExitCode {
    let config = match AppConfig::load() {
        Ok(config) => config,
        Err(error) => {
            eprintln!("configuration failed: {error}");
            return ExitCode::FAILURE;
        }
    };

    if let Err(error) = init_tracing(config.logging()) {
        eprintln!("tracing initialization failed: {error}");
        return ExitCode::FAILURE;
    }

    match run_server(Arc::new(config)).await {
        Ok(()) => ExitCode::SUCCESS,
        Err(error) => {
            tracing::error!(%error, "server failed");
            ExitCode::FAILURE
        }
    }
}

async fn run_server(
    config: Arc<AppConfig>,
) -> Result<(), Box<dyn std::error::Error + Send + Sync>> {
    let address = config.server().socket_address();
    let listener = tokio::net::TcpListener::bind(address).await?;

    let state = AppState {
        config,
        started_at: Instant::now(),
        request_count: Arc::new(AtomicU64::new(0)),
    };

    tracing::info!(
        application = %state.config.app_name(),
        version = env!("CARGO_PKG_VERSION"),
        environment = %&state.config.environment(),
        %address,
        "Server is listening"
    );
    axum::serve(listener, build_router(state)).await?;

    Ok(())
}
