use std::{
    net::SocketAddr,
    sync::{atomic::AtomicU64, Arc},
    time::Instant,
};

use roomsense_backned::{
    app::build_router,
    config::AppConfig,
    state::AppState,
};

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    let config = Arc::new(AppConfig::load()?);
    let address = SocketAddr::new(config.server().host(), config.server().port());
    let listener = tokio::net::TcpListener::bind(address).await?;

    let state = AppState {
        config,
        started_at: Instant::now(),
        request_count: Arc::new(AtomicU64::new(0)),
    };

    println!("Listening on http://{address}");
    axum::serve(listener, build_router(state)).await?;

    Ok(())
}