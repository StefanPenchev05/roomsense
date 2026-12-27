mod support;

use std::sync::atomic::Ordering;

use axum::{
    Router,
    body::{Body, to_bytes},
    http::{Method, Request, StatusCode},
    response::Response,
};
use serde_json::{Value, json};
use tower::ServiceExt;

async fn send(app: Router, method: Method, uri: &str) -> Response {
    app.oneshot(
        Request::builder()
            .method(method)
            .uri(uri)
            .body(Body::empty())
            .expect("valid test request"),
    )
    .await
    .expect("router request should complete")
}

#[tokio::test]
async fn health_route_returns_expected_contract_and_counts_request() {
    let (app, request_count) = support::test_app();
    let response = send(app, Method::GET, "/api/v1/health/live").await;

    assert_eq!(response.status(), StatusCode::OK);
    let body = to_bytes(response.into_body(), 1024)
        .await
        .expect("read response body");
    let json: Value = serde_json::from_slice(&body).expect("health response is JSON");
    assert_eq!(json, json!({ "status": "ok" }));
    assert_eq!(request_count.load(Ordering::Relaxed), 1);
}

#[tokio::test]
async fn root_route_uses_configured_app_name() {
    let (app, _) = support::test_app();
    let response = send(app, Method::GET, "/").await;

    assert_eq!(response.status(), StatusCode::OK);
    let body = to_bytes(response.into_body(), 1024)
        .await
        .expect("read response body");
    assert_eq!(&body[..], b"RoomSense");
}

#[tokio::test]
async fn unknown_route_returns_not_found_and_is_counted() {
    let (app, request_count) = support::test_app();
    let response = send(app, Method::GET, "/unknown").await;

    assert_eq!(response.status(), StatusCode::NOT_FOUND);
    assert_eq!(request_count.load(Ordering::Relaxed), 1);
}

#[tokio::test]
async fn unsupported_method_returns_method_not_allowed_and_is_counted() {
    let (app, request_count) = support::test_app();
    let response = send(app, Method::POST, "/api/v1/health/live").await;

    assert_eq!(response.status(), StatusCode::METHOD_NOT_ALLOWED);
    assert_eq!(request_count.load(Ordering::Relaxed), 1);
}
