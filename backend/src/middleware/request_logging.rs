use std::{
    convert::Infallible,
    sync::{
        Arc,
        atomic::{AtomicU64, Ordering::Relaxed},
    },
    time::Duration,
};

use axum::{
    body::Body,
    extract::Request,
    response::{IntoResponse, Response},
    routing::Route,
};
use tower::{Layer, Service};
use tower_http::{classify::ServerErrorsFailureClass, trace::TraceLayer};
use tracing::Span;

pub fn request_logging(
    request_count: Arc<AtomicU64>,
) -> impl Layer<
    Route,
    Service: Service<
        Request<Body>,
        Error = Infallible,
        Response: IntoResponse,
        Future: Send + 'static,
    > + Clone
                 + Send
                 + Sync
                 + 'static,
> + Clone
+ Send
+ Sync
+ 'static {
    TraceLayer::new_for_http()
        .make_span_with(move |request: &Request<Body>| {
            let request_number = request_count.fetch_add(1, Relaxed) + 1;

            tracing::info_span!(
                "http_request",
                request_number,
                method = %request.method(),
                path = %request.uri().path(),
            )
        })
        .on_request(|_request: &Request<Body>, span: &Span| {
            tracing::info!(parent: span, "request started");
        })
        .on_response(
            |response: &Response<Body>, latency: Duration, span: &Span| {
                tracing::info!(
                    parent: span,
                    status = response.status().as_u16(),
                    latency_us = latency.as_secs_f64() * 1_000_000.0,
                    "request completed"
                );
            },
        )
        .on_failure(
            |failure: ServerErrorsFailureClass, latency: Duration, span: &Span| {
                tracing::error!(
                    parent: span,
                    failure = ?failure,
                    latency_us = latency.as_secs_f64() * 1_000_000.0,
                    "request failed"
                );
            },
        )
}
