use roomsense_backned::app::build_router;

use tokio::net::TcpListener;

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    let listener = TcpListener::bind("127.0.0.1:5000").await?;

    println!("Listening on http://127.0.0.1:5000");
    axum::serve(listener, build_router()).await?;

    Ok(())
}
