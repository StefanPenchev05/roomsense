use std::{
    process::ExitCode,
    sync::{Arc, atomic::AtomicU64},
    time::Instant,
};

use roomsense_backend::{
    app::build_router,
    config::AppConfig,
    lifecycle::{shutdown::shutdown_signal, worker::run_background_worker},
    observability::init_tracing,
    state::AppState,
};
use tokio_util::sync::CancellationToken;

use anyhow::{Context, Result};

#[tokio::main]
async fn main() -> ExitCode {
    let config = match AppConfig::load().context("loading application configuration") {
        Ok(config) => config,
        Err(error) => {
            eprintln!("{error:#}");
            return ExitCode::FAILURE;
        }
    };

    if let Err(error) = init_tracing(config.logging()).context("initializing tracing subscriber") {
        eprintln!("{error:#}");
        return ExitCode::FAILURE;
    }

    match run_server(Arc::new(config)).await {
        Ok(()) => ExitCode::SUCCESS,
        Err(error) => {
            tracing::error!(error = %format!("{error:#}"), "server failed");
            ExitCode::FAILURE
        }
    }
}

async fn run_server(config: Arc<AppConfig>) -> Result<()> {
    let address = config.server().socket_address();
    let listener = tokio::net::TcpListener::bind(address)
        .await
        .with_context(|| format!("Failed to bind to {address}"))?;

    let shutdown_token = CancellationToken::new();
    let state = AppState {
        config,
        started_at: Instant::now(),
        request_count: Arc::new(AtomicU64::new(0)),
        shutdown_token: shutdown_token.clone(),
    };
    let worker = tokio::spawn(run_background_worker(state.shutdown_token.clone()));

    tracing::info!(
        application = %state.config.app_name(),
        version = env!("CARGO_PKG_VERSION"),
        environment = %&state.config.environment(),
        %address,
        "Server is listening"
    );
    let signal_token = shutdown_token.clone();
    let server_result = axum::serve(listener, build_router(state))
        .with_graceful_shutdown(async move {
            if let Err(error) = shutdown_signal().await {
                tracing::error!(
                    error = %format!("{error:#}"),
                    "shutdown signal handler failed"
                );
            }
            tracing::info!("cancelling background tasks");
            signal_token.cancel();
        })
        .await;

    shutdown_token.cancel();
    worker.await.context("background worker task failed")?;
    server_result.context("HTTP server failed while serving requests")?;

    Ok(())
}
