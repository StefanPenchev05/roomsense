use anyhow::{Context, Result};

/// Waits for Ctrl+C, or for SIGTERM on Unix.
pub async fn shutdown_signal() -> Result<()> {
    #[cfg(unix)]
    let received_signal = {
        use tokio::signal::unix::{SignalKind, signal};

        let mut terminate =
            signal(SignalKind::terminate()).context("registering SIGTERM handler")?;

        tokio::select! {
            result = tokio::signal::ctrl_c() => {
                result.context("waiting for Ctrl+C")?;
                "SIGINT"
            }
            _ = terminate.recv() => "SIGTERM",
        }
    };

    #[cfg(not(unix))]
    let received_signal = {
        tokio::signal::ctrl_c()
            .await
            .context("waiting for Ctrl+C")?;
        "Ctrl+C"
    };

    tracing::info!(signal = received_signal, "shutdown signal received");
    Ok(())
}
