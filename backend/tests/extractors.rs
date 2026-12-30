use axum::{
    Json, Router,
    body::{Body, to_bytes},
    extract::{Path, Query},
    http::{Method, Request, StatusCode},
    response::Response,
    routing::get,
};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use tower::ServiceExt;

#[derive(Debug, Deserialize, Serialize)]
struct Filters {
    category: Option<String>,
    limit: Option<u32>,
}

#[derive(Debug, Deserialize, Serialize)]
struct CreateItem {
    name: String,
}

fn extractor_router() -> Router {
    Router::new()
        .route("/items/{id}", get(path_handler))
        .route("/items", get(query_handler).post(json_handler))
}

async fn path_handler(Path(id): Path<u64>) -> String {
    id.to_string()
}

async fn query_handler(Query(filters): Query<Filters>) -> Json<Filters> {
    Json(filters)
}

async fn json_handler(Json(item): Json<CreateItem>) -> Json<CreateItem> {
    Json(item)
}

async fn send(app: Router, method: Method, uri: &str, body: Body) -> Response {
    app.oneshot(
        Request::builder()
            .method(method)
            .uri(uri)
            .header("content-type", "application/json")
            .body(body)
            .expect("valid test request"),
    )
    .await
    .expect("router request should complete")
}

#[tokio::test]
async fn path_extractor_parses_numeric_identifier() {
    let response = send(extractor_router(), Method::GET, "/items/42", Body::empty()).await;

    assert_eq!(response.status(), StatusCode::OK);
    let body = to_bytes(response.into_body(), 1024)
        .await
        .expect("read response body");
    assert_eq!(&body[..], b"42");
}

#[tokio::test]
async fn path_extractor_rejects_non_numeric_identifier() {
    let response = send(
        extractor_router(),
        Method::GET,
        "/items/not-a-number",
        Body::empty(),
    )
    .await;

    assert_eq!(response.status(), StatusCode::BAD_REQUEST);
}

#[tokio::test]
async fn query_extractor_supports_optional_filters() {
    let response = send(
        extractor_router(),
        Method::GET,
        "/items?category=study",
        Body::empty(),
    )
    .await;

    assert_eq!(response.status(), StatusCode::OK);
    let body = to_bytes(response.into_body(), 1024)
        .await
        .expect("read response body");
    let value: Value = serde_json::from_slice(&body).expect("query response is JSON");
    assert_eq!(value, json!({ "category": "study", "limit": null }));
}

#[tokio::test]
async fn query_extractor_rejects_invalid_filter() {
    let response = send(
        extractor_router(),
        Method::GET,
        "/items?limit=not-a-number",
        Body::empty(),
    )
    .await;

    assert_eq!(response.status(), StatusCode::BAD_REQUEST);
}

#[tokio::test]
async fn json_extractor_deserializes_request_body() {
    let response = send(
        extractor_router(),
        Method::POST,
        "/items",
        Body::from(r#"{"name":"Desk"}"#),
    )
    .await;

    assert_eq!(response.status(), StatusCode::OK);
    let body = to_bytes(response.into_body(), 1024)
        .await
        .expect("read response body");
    let value: Value = serde_json::from_slice(&body).expect("created item is JSON");
    assert_eq!(value, json!({ "name": "Desk" }));
}

#[tokio::test]
async fn json_extractor_rejects_invalid_body() {
    let response = send(
        extractor_router(),
        Method::POST,
        "/items",
        Body::from(r#"{"name":42}"#),
    )
    .await;

    assert_eq!(response.status(), StatusCode::UNPROCESSABLE_ENTITY);
}
