use std::{
    sync::{
        Arc,
        atomic::{AtomicU64, Ordering::Relaxed},
    },
    time::Duration,
};

use tower_http::{classify::ServerErrorsFailureClass, trace::TraceLayer};
use tracing::Span;

pub fn with_request_logging<S>(
    router: axum::Router<S>,
    request_count: Arc<AtomicU64>,
) -> axum::Router<S>
where
    S: Clone + Send + Sync + 'static,
{
    router.layer(
        TraceLayer::new_for_http()
            .make_span_with(move |request: &axum::http::Request<_>| {
                let request_number = request_count.fetch_add(1, Relaxed) + 1;

                tracing::info_span!(
                    "http_request",
                    request_number,
                    method = %request.method(),
                    path = request.extensions().get::<axum::extract::MatchedPath>().map_or("<unmatched>",|p|p.as_str()),
                )
            })
            .on_request(|_request: &axum::http::Request<_>, span: &Span| {
                tracing::info!(parent: span, "request started");
            })
            .on_response(
                |response: &axum::http::Response<_>, latency: Duration, span: &Span| {
                    tracing::info!(
                        parent: span,
                        status = %response.status(),
                        latency = ?latency,
                        "request completed"
                    );
                },
            )
            .on_failure(
                |failure: ServerErrorsFailureClass, latency: Duration, span: &Span| {
                    tracing::error!(
                        parent: span,
                        failure = ?failure,
                        latency = ?latency,
                        "request failed"
                    );
                },
            ),
    )
}
