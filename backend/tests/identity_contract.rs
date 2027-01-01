mod support;
use axum::{
    body::{Body, to_bytes},
    http::{Request, StatusCode, header},
};
use serde_json::{Value, json};
use support::test_app;
use tower::ServiceExt;

#[tokio::test]
async fn contract_routes_and_security_match_the_router() {
    let (app, _) = test_app();
    let response = app
        .clone()
        .oneshot(Request::get("/openapi.json").body(Body::empty()).unwrap())
        .await
        .unwrap();
    let spec: Value =
        serde_json::from_slice(&to_bytes(response.into_body(), 1024 * 1024).await.unwrap())
            .unwrap();
    assert_eq!(spec["openapi"], "3.1.0");
    let paths = spec["paths"].as_object().unwrap();
    assert_eq!(
        paths
            .values()
            .map(|p| p.as_object().unwrap().len())
            .sum::<usize>(),
        21
    );
    assert!(!paths.contains_key("/api/v1/telemetry"));
    for scheme in ["userSession", "deviceCredential"] {
        assert_eq!(
            spec["components"]["securitySchemes"][scheme]["scheme"],
            "bearer"
        );
    }
    let schemas = &spec["components"]["schemas"];
    assert_eq!(
        schemas["Register"]["properties"]["password"]["writeOnly"],
        true
    );
    assert_eq!(schemas["Register"]["additionalProperties"], false);
    assert_eq!(
        paths["/api/v1/auth/login"]["post"]["responses"]["429"]["content"]["application/json"]["schema"]
            ["$ref"],
        "#/components/schemas/ErrorResponse"
    );
    assert_eq!(
        paths["/api/v1/auth/password/reset"]["post"]["requestBody"]["content"]["application/json"]
            ["schema"]["$ref"],
        "#/components/schemas/Reset"
    );
    assert!(
        schemas["UserView"]["properties"]
            .get("password_hash")
            .is_none()
    );
    for (path, item) in paths {
        let uri = ["session_id", "user_id", "device_id", "credential_id"]
            .into_iter()
            .fold(path.clone(), |s, id| {
                s.replace(&format!("{{{id}}}"), &uuid::Uuid::nil().to_string())
            });
        for (method, op) in item.as_object().unwrap() {
            let protected = !path.contains("/health/")
                && (!path.contains("/auth/") || path.ends_with("/logout"));
            let res = app
                .clone()
                .oneshot(
                    Request::builder()
                        .method(method.to_uppercase().as_str())
                        .uri(&uri)
                        .body(Body::empty())
                        .unwrap(),
                )
                .await
                .unwrap();
            if protected {
                assert_eq!(op["security"], json!([{"userSession":[]}]));
                assert_eq!(res.status(), StatusCode::UNAUTHORIZED, "{method} {uri}");
                assert!(res.headers().contains_key(header::WWW_AUTHENTICATE));
            } else {
                assert!(op.get("security").is_none());
                assert!(
                    op["responses"].get(res.status().as_str()).is_some(),
                    "{method} {uri}"
                );
            }
        }
    }
}

#[tokio::test]
async fn invalid_input_and_missing_database_use_safe_envelopes() {
    let (app, _) = test_app();
    for (body, code) in [
        ("{".to_string(), 400),
        (
            json!({"email":"a@b.test","password":"synthetic","role":"administrator"}).to_string(),
            422,
        ),
        (
            json!({"email":"a@b.test","password":"synthetic"}).to_string(),
            503,
        ),
        ("x".repeat(16385), 413),
    ] {
        let req = Request::post("/api/v1/auth/login")
            .header(header::CONTENT_TYPE, "application/json")
            .body(Body::from(body))
            .unwrap();
        let res = app.clone().oneshot(req).await.unwrap();
        assert_eq!(res.status(), code);
        assert_eq!(res.headers()[header::CACHE_CONTROL], "no-store");
        let body: Value =
            serde_json::from_slice(&to_bytes(res.into_body(), 1024).await.unwrap()).unwrap();
        assert!(body["error"]["code"].is_string());
        assert!(!body.to_string().contains("synthetic"));
    }
    for value in ["Basic xyz", "Bearer ", "Bearer one two", "Bearer xyz"] {
        let req = Request::get("/api/v1/account/me")
            .header(header::AUTHORIZATION, value)
            .header("cf-access-authenticated-user-email", "admin@example.test")
            .body(Body::empty())
            .unwrap();
        assert_eq!(app.clone().oneshot(req).await.unwrap().status(), 401);
    }
    let mut req = Request::get("/api/v1/account/me");
    for _ in 0..2 {
        req = req.header(header::AUTHORIZATION, format!("Bearer {}", "z".repeat(47)));
    }
    assert_eq!(
        app.oneshot(req.body(Body::empty()).unwrap())
            .await
            .unwrap()
            .status(),
        401
    );
}
