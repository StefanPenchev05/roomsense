use tokio_util::sync::CancellationToken;

pub async fn run_background_worker(token: CancellationToken) {
    tracing::info!("background worker started");
    token.cancelled().await;
    tracing::info!("background worker stopped");
}
