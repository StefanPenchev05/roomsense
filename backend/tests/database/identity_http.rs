use super::repositories::fixture;
use anyhow::Result;
use axum::{
    Router,
    body::{Body, to_bytes},
    extract::Path,
    http::{Request, StatusCode, header},
    routing::get,
};
use roomsense_backend::{
    api::{authentication::AuthenticatedDevice, error::ApiError},
    app::build_router,
};
use serde_json::{Value, json};
use sqlx::Executor;
use tower::ServiceExt;
use uuid::Uuid;

const ONE: &str = "one@example.test";
const TWO: &str = "two@example.test";
const PASS: &str = "synthetic account passphrase";
const NEXT: &str = "different synthetic test phrase";

struct Client(Router);
impl Client {
    async fn call(&self, method: &str, path: &str, token: &str, data: Value, status: u16) -> Value {
        let mut req = Request::builder()
            .method(method)
            .uri(format!("/api/v1{path}"))
            .header(header::CONTENT_TYPE, "application/json")
            .header(header::HOST, "untrusted.example.test")
            .header("cf-connecting-ip", "192.0.2.1");
        if !token.is_empty() {
            req = req.header(header::AUTHORIZATION, format!("Bearer {token}"));
        }
        let res = self
            .0
            .clone()
            .oneshot(req.body(Body::from(data.to_string())).unwrap())
            .await
            .unwrap();
        assert_eq!(res.status(), status, "{method} {path}");
        if !path.starts_with("/probe/") {
            assert_eq!(res.headers()[header::CACHE_CONTROL], "no-store");
        }
        if status == 401 {
            assert!(
                res.headers()[header::WWW_AUTHENTICATE]
                    .to_str()
                    .unwrap()
                    .starts_with("Bearer")
            );
        }
        if status == 429 {
            assert_eq!(res.headers()[header::RETRY_AFTER], "60");
        }
        let bytes = to_bytes(res.into_body(), 65536).await.unwrap();
        if matches!(status, 202 | 204) {
            assert!(bytes.is_empty());
            return Value::Null;
        }
        let text = std::str::from_utf8(&bytes).unwrap();
        for secret in [
            PASS,
            NEXT,
            "password_hash",
            "$argon2",
            "token_hash",
            "credential_hash",
        ] {
            assert!(!text.contains(secret), "sensitive response for {path}");
        }
        let value: Value = serde_json::from_slice(&bytes).unwrap();
        if status >= 400 {
            assert!(value["error"]["code"].is_string());
            assert!(value["error"]["message"].is_string());
        }
        value
    }

    async fn signup(&self, email: &str) -> String {
        let user = self
            .call("POST", "/auth/register", "", registration(email), 201)
            .await;
        assert_eq!(user["roles"], json!(["viewer"]));
        user["id"].as_str().unwrap().to_owned()
    }
    async fn login(&self, email: &str, password: &str) -> String {
        let data = self
            .call(
                "POST",
                "/auth/login",
                "",
                json!({"email":email,"password":password}),
                200,
            )
            .await;
        data["token"].as_str().unwrap().to_owned()
    }
    async fn get(&self, path: &str, token: &str, status: u16) -> Value {
        self.call("GET", path, token, Value::Null, status).await
    }
}
fn registration(email: &str) -> Value {
    json!({"email":email,"first_name":"Sample","last_name":"User","password":PASS})
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn public_signup_profile_session_ownership_and_password_change() -> Result<()> {
    let (state, mut db) = fixture("account_http").await?;
    let c = Client(build_router(state.clone()));
    let mut bad = registration(ONE);
    bad["role"] = json!("administrator");
    c.call("POST", "/auth/register", "", bad, 422).await;
    c.signup(ONE).await;
    c.call(
        "POST",
        "/auth/register",
        "",
        registration("ONE@example.test"),
        409,
    )
    .await;
    c.signup(TWO).await;
    let wrong = c
        .call(
            "POST",
            "/auth/login",
            "",
            json!({"email":ONE,"password":"wrong"}),
            401,
        )
        .await;
    let unknown = c
        .call(
            "POST",
            "/auth/login",
            "",
            json!({"email":"absent@example.test","password":"wrong"}),
            401,
        )
        .await;
    assert_eq!(wrong, unknown);
    let a = c.login(ONE, PASS).await;
    let b = c.login(TWO, PASS).await;
    c.get("/admin/users", &a, 403).await;
    c.call(
        "PATCH",
        "/account/me",
        &a,
        json!({"first_name":"A","last_name":"B","status":"active","roles":["administrator"]}),
        422,
    )
    .await;
    c.call(
        "PATCH",
        "/account/me",
        &a,
        json!({"first_name":"A","last_name":"B"}),
        204,
    )
    .await;
    assert_eq!(c.get("/account/me", &a, 200).await["first_name"], "A");
    let list = c.get("/account/sessions", &a, 200).await;
    assert_eq!(list[0]["current"], true);
    assert!(list[0].get("token").is_none());
    let path = format!("/account/sessions/{}", list[0]["id"].as_str().unwrap());
    c.call("DELETE", &path, &b, Value::Null, 404).await;
    let other = c.login(ONE, PASS).await;
    c.call(
        "POST",
        "/account/password/change",
        &a,
        json!({"current_password":"wrong","new_password":NEXT}),
        401,
    )
    .await;
    c.call(
        "POST",
        "/account/password/change",
        &a,
        json!({"current_password":PASS,"new_password":NEXT}),
        204,
    )
    .await;
    c.get("/account/me", &other, 401).await;
    c.get("/account/me", &a, 200).await;
    c.call(
        "POST",
        "/auth/login",
        "",
        json!({"email":ONE,"password":PASS}),
        401,
    )
    .await;
    let other = c.login(ONE, NEXT).await;
    c.call(
        "POST",
        "/account/sessions/revoke-others",
        &a,
        Value::Null,
        204,
    )
    .await;
    c.get("/account/me", &other, 401).await;
    c.call("DELETE", &path, &a, Value::Null, 204).await;
    c.get("/account/me", &a, 401).await;
    c.call("POST", "/auth/logout", &b, Value::Null, 204).await;
    c.call("POST", "/auth/logout", &b, Value::Null, 401).await;
    let a = c.login(ONE, NEXT).await;
    db.execute("UPDATE identity.sessions SET expires_at=now() WHERE revoked_at IS NULL")
        .await?;
    c.get("/account/me", &a, 401).await;
    state.close().await;
    c.get("/account/me", &a, 503).await;
    Ok(())
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn generic_recovery_concurrent_claim_expiry_and_limits() -> Result<()> {
    let (state, mut db) = fixture("reset_http").await?;
    let c = Client(build_router(state.clone()));
    c.signup(ONE).await;
    let a = c.login(ONE, PASS).await;
    let inbox = state.services()?.test_inbox.as_ref().unwrap();
    let forgot = |email: &str, status| {
        c.call(
            "POST",
            "/auth/password/forgot",
            "",
            json!({"email":email}),
            status,
        )
    };
    assert_eq!(forgot(TWO, 202).await, forgot(ONE, 202).await);
    let link = inbox.take().unwrap().1;
    let token = link.strip_prefix("https://example.test/reset#").unwrap();
    db.execute("UPDATE identity.password_reset_tokens SET expires_at=now()")
        .await?;
    let reset = |token: &str| {
        c.call(
            "POST",
            "/auth/password/reset",
            "",
            json!({"token":token,"new_password":NEXT}),
            422,
        )
    };
    reset(token).await;
    forgot(ONE, 202).await;
    let link = inbox.take().unwrap().1;
    let token = link.strip_prefix("https://example.test/reset#").unwrap();
    let claim = || {
        c.0.clone().oneshot(
            Request::post("/api/v1/auth/password/reset")
                .header(header::CONTENT_TYPE, "application/json")
                .body(Body::from(
                    json!({"token":token,"new_password":NEXT}).to_string(),
                ))
                .unwrap(),
        )
    };
    let (x, y) = tokio::join!(claim(), claim());
    let mut codes = [x?.status().as_u16(), y?.status().as_u16()];
    codes.sort();
    assert_eq!(codes, [204, 422]);
    reset(token).await;
    c.get("/account/me", &a, 401).await;
    c.login(ONE, NEXT).await;
    forgot(ONE, 202).await;
    forgot(ONE, 429).await;
    c.call(
        "POST",
        "/auth/password/reset",
        "",
        json!({"token":token,"new_password":PASS}),
        429,
    )
    .await;
    state.close().await;
    Ok(())
}

async fn probe(
    AuthenticatedDevice(device): AuthenticatedDevice,
    Path(claimed): Path<String>,
) -> Result<StatusCode, ApiError> {
    if !device.allows_telemetry(&claimed) {
        return Err(ApiError::Forbidden);
    }
    Ok(StatusCode::NO_CONTENT)
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn live_roles_device_separation_and_deactivation() -> Result<()> {
    let (state, mut db) = fixture("device_http").await?;
    let c = Client(
        build_router(state.clone()).merge(
            Router::new()
                .route("/api/v1/probe/{serial}", get(probe))
                .with_state(state.clone()),
        ),
    );
    let owner = c.signup(ONE).await;
    let member = c.signup(TWO).await;
    let admin = c.login(ONE, PASS).await;
    let token = c.login(TWO, PASS).await;
    c.get("/admin/users", &admin, 403).await;
    sqlx::query("UPDATE identity.user_roles SET role_id=(SELECT id FROM identity.roles WHERE name='administrator') WHERE user_id=$1")
        .bind(Uuid::parse_str(&owner)?).execute(&mut db).await?;
    c.get("/admin/users", &admin, 200).await;
    c.call(
        "PUT",
        &format!("/admin/users/{owner}/roles"),
        &admin,
        json!({"role":"viewer"}),
        403,
    )
    .await;
    let role = format!("/admin/users/{member}/roles");
    c.call("PUT", &role, &admin, json!({"role":"operator"}), 204)
        .await;
    assert_eq!(
        c.get("/account/me", &token, 200).await["roles"],
        json!(["operator"])
    );
    let device: Uuid = sqlx::query_scalar("SELECT id FROM devices.devices")
        .fetch_one(&mut db)
        .await?;
    let path = format!("/devices/{device}/credentials");
    c.call("POST", &path, &token, json!({}), 403).await;
    let issued = c
        .call("POST", &path, &admin, json!({"ttl_seconds":600}), 201)
        .await;
    let raw = issued["token"].as_str().unwrap();
    assert!(!c.get(&path, &admin, 200).await.to_string().contains(raw));
    c.get("/account/me", raw, 401).await;
    c.get("/probe/unit-01", &admin, 401).await;
    c.get("/probe/other", raw, 403).await;
    c.get("/probe/unit-01", raw, 204).await;
    c.call(
        "DELETE",
        &format!("{path}/{}", issued["credential"]["id"].as_str().unwrap()),
        &admin,
        Value::Null,
        204,
    )
    .await;
    c.get("/probe/unit-01", raw, 401).await;
    let issued = c.call("POST", &path, &admin, json!({}), 201).await;
    c.call(
        "POST",
        &format!("/devices/{device}/deactivate"),
        &token,
        Value::Null,
        204,
    )
    .await;
    c.get("/probe/unit-01", issued["token"].as_str().unwrap(), 401)
        .await;
    c.call("PUT", &role, &admin, json!({"role":"viewer"}), 204)
        .await;
    c.call(
        "POST",
        &format!("/devices/{device}/deactivate"),
        &token,
        Value::Null,
        403,
    )
    .await;
    let status = format!("/admin/users/{member}/status");
    c.call("PATCH", &status, &admin, json!({"active":false}), 204)
        .await;
    c.get("/account/me", &token, 401).await;
    c.call(
        "POST",
        "/auth/login",
        "",
        json!({"email":TWO,"password":PASS}),
        401,
    )
    .await;
    c.call("PATCH", &status, &admin, json!({"active":true}), 204)
        .await;
    c.get("/account/me", &token, 401).await;
    state.close().await;
    Ok(())
}

#[tokio::test]
#[ignore = "run tests/database/run.sh with Docker"]
async fn budgets_are_scoped_by_operation_and_normalized_identity() -> Result<()> {
    let (state, _db) = fixture("budget_http").await?;
    let c = Client(
        build_router(state.clone()).merge(
            Router::new()
                .route("/api/v1/probe/{serial}", get(probe))
                .with_state(state.clone()),
        ),
    );
    for n in 0..4 {
        let mut data = registration(if n % 2 == 0 { ONE } else { "ONE@example.test" });
        data["password"] = json!("short");
        c.call(
            "POST",
            "/auth/register",
            "",
            data,
            if n == 3 { 429 } else { 422 },
        )
        .await;
    }
    for n in 0..11 {
        c.call(
            "POST",
            "/auth/login",
            "",
            json!({"email":ONE,"password":"bad"}),
            if n == 10 { 429 } else { 401 },
        )
        .await;
    }
    for n in 0..121 {
        c.get(
            "/probe/unit-01",
            &"x".repeat(47),
            if n == 120 { 429 } else { 401 },
        )
        .await;
    }
    c.signup(TWO).await;
    c.login(TWO, PASS).await;
    state.close().await;
    Ok(())
}
