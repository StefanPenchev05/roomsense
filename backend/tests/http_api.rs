mod support;

use std::sync::atomic::Ordering;

use axum::{
    Router,
    body::{Body, to_bytes},
    http::{Method, Request, StatusCode, header},
    response::{IntoResponse, Response},
};
use roomsense_backend::api::error::ApiError;
use serde_json::{Value, json};
use tokio::task::JoinSet;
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
    assert_eq!(
        response.headers().get(header::CONTENT_TYPE).unwrap(),
        "application/json"
    );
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
    assert_eq!(
        response.headers().get(header::CONTENT_TYPE).unwrap(),
        "application/json"
    );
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
    assert_eq!(
        response.headers().get(header::CONTENT_TYPE).unwrap(),
        "text/plain; charset=utf-8"
    );
    let body = to_bytes(response.into_body(), 1024)
        .await
        .expect("read response body");
    assert_eq!(&body[..], b"RoomSense");
}

#[tokio::test]
async fn head_request_uses_get_route_without_a_response_body() {
    let (app, request_count) = support::test_app();
    let response = send(app, Method::HEAD, "/").await;

    assert_eq!(response.status(), StatusCode::OK);
    assert_eq!(
        response.headers().get(header::CONTENT_TYPE).unwrap(),
        "text/plain; charset=utf-8"
    );
    assert!(
        to_bytes(response.into_body(), 1024)
            .await
            .expect("read HEAD response body")
            .is_empty()
    );
    assert_eq!(request_count.load(Ordering::Relaxed), 1);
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
    let allowed_methods = response
        .headers()
        .get(header::ALLOW)
        .expect("405 response includes Allow header")
        .to_str()
        .expect("Allow header is valid text")
        .split(',')
        .map(str::trim)
        .collect::<Vec<_>>();

    assert!(allowed_methods.contains(&"GET"));
    assert!(allowed_methods.contains(&"HEAD"));
    assert!(!allowed_methods.contains(&"POST"));

    assert_api_error(
        response,
        StatusCode::METHOD_NOT_ALLOWED,
        "METHOD_NOT_ALLOWED",
        "The HTTP method is not allowed for this resource.",
    )
    .await;
    assert_eq!(request_count.load(Ordering::Relaxed), 1);
}

#[tokio::test]
async fn sequential_requests_share_the_request_counter() {
    let (app, request_count) = support::test_app();

    for expected_count in 1..=3 {
        let response = send(app.clone(), Method::GET, "/").await;
        assert_eq!(response.status(), StatusCode::OK);
        assert_eq!(request_count.load(Ordering::Relaxed), expected_count);
    }
}

#[tokio::test]
async fn one_hundred_concurrent_requests_are_counted() {
    let (app, request_count) = support::test_app();
    let mut tasks = JoinSet::new();

    for _ in 0..100 {
        let app = app.clone();
        tasks.spawn(async move { send(app, Method::GET, "/").await.status() });
    }

    while let Some(result) = tasks.join_next().await {
        assert_eq!(result.expect("request task should finish"), StatusCode::OK);
    }
    assert_eq!(request_count.load(Ordering::Relaxed), 100);
}

#[tokio::test]
async fn all_api_error_variants_have_stable_http_mappings() {
    for (error, status, code, message) in [
        (
            ApiError::BadRequest,
            StatusCode::BAD_REQUEST,
            "BAD_REQUEST",
            "The request was invalid.",
        ),
        (
            ApiError::Unauthorized,
            StatusCode::UNAUTHORIZED,
            "UNAUTHORIZED",
            "Authentication is required.",
        ),
        (
            ApiError::Forbidden,
            StatusCode::FORBIDDEN,
            "FORBIDDEN",
            "You are not allowed to perform this action.",
        ),
        (
            ApiError::NotFound,
            StatusCode::NOT_FOUND,
            "NOT_FOUND",
            "The requested resource was not found.",
        ),
        (
            ApiError::MethodNotAllowed,
            StatusCode::METHOD_NOT_ALLOWED,
            "METHOD_NOT_ALLOWED",
            "The HTTP method is not allowed for this resource.",
        ),
        (
            ApiError::Conflict,
            StatusCode::CONFLICT,
            "CONFLICT",
            "The request conflicts with the current state.",
        ),
        (
            ApiError::internal(anyhow::anyhow!("sensitive internal details")),
            StatusCode::INTERNAL_SERVER_ERROR,
            "INTERNAL_SERVER_ERROR",
            "An internal server error occurred.",
        ),
        (
            ApiError::service_unavailable(anyhow::anyhow!("private dependency outage")),
            StatusCode::SERVICE_UNAVAILABLE,
            "SERVICE_UNAVAILABLE",
            "The service is temporarily unavailable.",
        ),
    ] {
        assert_api_error(error.into_response(), status, code, message).await;
    }
}

#[tokio::test]
async fn readiness_requires_postgres_even_when_the_process_is_live() {
    let (app, _) = support::test_app();
    let response = send(app, Method::GET, "/api/v1/health/ready").await;
    assert_api_error(
        response,
        StatusCode::SERVICE_UNAVAILABLE,
        "SERVICE_UNAVAILABLE",
        "The service is temporarily unavailable.",
    )
    .await;
}

#[test]
fn persistence_errors_keep_the_existing_status_contract() {
    use roomsense_backend::application::PersistenceError::*;
    for (failure, code) in [
        (NotFound, StatusCode::NOT_FOUND),
        (Conflict, StatusCode::CONFLICT),
        (InvalidReference, StatusCode::BAD_REQUEST),
        (InvalidInput, StatusCode::BAD_REQUEST),
        (Unavailable, StatusCode::SERVICE_UNAVAILABLE),
        (Retryable, StatusCode::SERVICE_UNAVAILABLE),
        (Incompatible, StatusCode::SERVICE_UNAVAILABLE),
        (Internal, StatusCode::INTERNAL_SERVER_ERROR),
    ] {
        assert_eq!(ApiError::from(failure).status_code(), code);
    }
}
