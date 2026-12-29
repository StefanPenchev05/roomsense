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

async fn assert_api_error(
    response: Response,
    expected_status: StatusCode,
    expected_code: &str,
    expected_message: &str,
) {
    assert_eq!(response.status(), expected_status);
    let body = to_bytes(response.into_body(), 1024)
        .await
        .expect("read error response body");
    let json: Value = serde_json::from_slice(&body).expect("error response is JSON");
    assert_eq!(
        json,
        json!({
            "error": {
                "code": expected_code,
                "message": expected_message,
            }
        })
    );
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

    assert_api_error(
        response,
        StatusCode::NOT_FOUND,
        "NOT_FOUND",
        "The requested resource was not found.",
    )
    .await;
    assert_eq!(request_count.load(Ordering::Relaxed), 1);
}

#[tokio::test]
async fn unknown_api_route_returns_json_not_found() {
    let (app, _) = support::test_app();
    let response = send(app, Method::GET, "/api/v1/unknown").await;

    assert_api_error(
        response,
        StatusCode::NOT_FOUND,
        "NOT_FOUND",
        "The requested resource was not found.",
    )
    .await;
}

#[tokio::test]
async fn unknown_health_route_returns_json_not_found() {
    let (app, _) = support::test_app();
    let response = send(app, Method::GET, "/api/v1/health/unknown").await;

    assert_api_error(
        response,
        StatusCode::NOT_FOUND,
        "NOT_FOUND",
        "The requested resource was not found.",
    )
    .await;
}

#[tokio::test]
async fn unsupported_method_returns_method_not_allowed_and_is_counted() {
    let (app, request_count) = support::test_app();
    let response = send(app, Method::POST, "/api/v1/health/live").await;

    assert_api_error(
        response,
        StatusCode::METHOD_NOT_ALLOWED,
        "METHOD_NOT_ALLOWED",
        "The HTTP method is not allowed for this resource.",
    )
    .await;
    assert_eq!(request_count.load(Ordering::Relaxed), 1);
}
