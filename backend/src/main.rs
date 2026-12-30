use std::{
    process::ExitCode,
    sync::{Arc, atomic::AtomicU64},
    time::{Duration, Instant},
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

const GRACEFUL_SHUTDOWN_TIMEOUT: Duration = Duration::from_secs(30);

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
    let mut worker = tokio::spawn(run_background_worker(state.shutdown_token.clone()));

    tracing::info!(
        application = %state.config.app_name(),
        version = env!("CARGO_PKG_VERSION"),
        environment = %&state.config.environment(),
        %address,
        "Server is listening"
    );
    let server_token = shutdown_token.clone();
    let mut server = tokio::spawn(async move {
        axum::serve(listener, build_router(state))
            .with_graceful_shutdown(async move {
                server_token.cancelled().await;
            })
            .await
    });

    let signal_error = match shutdown_signal().await {
        Ok(()) => None,
        Err(error) => {
            tracing::error!(
                error = %format!("{error:#}"),
                "shutdown signal handler failed"
            );
            Some(error)
        }
    };
    tracing::info!("cancelling background tasks");
    shutdown_token.cancel();

    let shutdown_result = tokio::time::timeout(GRACEFUL_SHUTDOWN_TIMEOUT, async {
        let (server_result, worker_result) = tokio::join!(&mut server, &mut worker);
        server_result
            .context("HTTP server task failed")?
            .context("HTTP server failed while serving requests")?;
        worker_result.context("background worker task failed")?;
        Ok::<(), anyhow::Error>(())
    })
    .await;

    match shutdown_result {
        Ok(result) => result?,
        Err(_) => {
            tracing::error!(
                timeout_seconds = GRACEFUL_SHUTDOWN_TIMEOUT.as_secs(),
                "graceful shutdown timed out"
            );
            server.abort();
            worker.abort();
            let _ = server.await;
            let _ = worker.await;
            return Err(anyhow::anyhow!(
                "graceful shutdown exceeded {} seconds",
                GRACEFUL_SHUTDOWN_TIMEOUT.as_secs()
            ));
        }
    }

    if let Some(error) = signal_error {
        return Err(error).context("shutdown signal handler failed");
    }

    Ok(())
}
