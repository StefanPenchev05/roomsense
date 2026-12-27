use std::{
    sync::{Arc, atomic::AtomicU64},
    time::Instant,
};

use roomsense_backned::{app::build_router, state::AppState};

use tokio::net::TcpListener;

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    let listener = TcpListener::bind("127.0.0.1:5000").await?;

    println!("Listening on http://127.0.0.1:5000");

    let state = AppState {
        app_name: Arc::from("RoomSense"),
        started_at: Instant::now(),
        request_count: Arc::from(AtomicU64::new(0u64)),
    };

    axum::serve(listener, build_router(state)).await?;

    Ok(())
}
