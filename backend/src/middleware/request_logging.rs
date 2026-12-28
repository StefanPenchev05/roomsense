use std::{sync::atomic::Ordering, time::Instant};

use axum::{
    extract::{Request, State},
    middleware::Next,
    response::Response,
};

use crate::state::AppState;

fn process_duration(started_time: Instant) -> String {
    format!("{:?}", started_time.elapsed())
}

pub async fn request_logging(
    State(state): State<AppState>,
    request: Request,
    next: Next,
) -> Response {
    let request_number = state.request_count.fetch_add(1, Ordering::Relaxed) + 1;

    let method = request.method().clone();
    let path = request.uri().path().to_owned();
    let started_time = Instant::now();

    let response = next.run(request).await;
    let duration = process_duration(started_time);

    tracing::info!(
        request_number,
        method = %method,
        path = %path,
        status = %response.status(),
        duration = %duration,
        "request completed"
    );
    response
}
