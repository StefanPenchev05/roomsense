//! Derive the operations and DTOs from handlers, then attach shared transport rules.
use super::identity::Contract;
use axum::Json;
use serde_json::{Value, json};
use std::sync::LazyLock;
use utoipa::OpenApi;

pub async fn document() -> Json<&'static Value> {
    static SPEC: LazyLock<Value> = LazyLock::new(build);
    Json(&SPEC)
}

fn build() -> Value {
    let mut spec = serde_json::to_value(Contract::openapi()).expect("serializable API contract");
    spec["components"]["securitySchemes"] = json!({
        "userSession":{"type":"http","scheme":"bearer","bearerFormat":"rsu_ opaque session","description":"Human sessions only. Absolute expiry and immediate revocation on next authentication."},
        "deviceCredential":{"type":"http","scheme":"bearer","bearerFormat":"rsd_ opaque node credential","description":"Future HTTPS telemetry only. No device ingress route is published yet."}
    });
    let errors = [
        ("400", "Malformed JSON, query, path or content type"),
        ("401", "Missing, invalid, expired or revoked credential"),
        ("403", "Access denied"),
        ("404", "Resource absent or inaccessible"),
        ("409", "Conflicting record"),
        ("413", "JSON body exceeds 16384 bytes"),
        ("422", "Invalid fields, password policy or recovery token"),
        ("429", "Request budget or hashing capacity exhausted"),
        ("500", "Unexpected service failure"),
        ("503", "Dependency unavailable or request timed out"),
    ];
    for (path, item) in spec["paths"].as_object_mut().unwrap() {
        for operation in item.as_object_mut().unwrap().values_mut() {
            let body = operation.get("requestBody").is_some();
            let protected = operation.get("security").is_some();
            let id = operation["operationId"].as_str().unwrap_or("").to_owned();
            for (code, message) in errors {
                let include = match code {
                    "400" => body || path.contains('{') || id == "users",
                    "401" => protected || id == "login",
                    "403" => protected,
                    "404" => protected,
                    "409" => id == "register",
                    "413" | "422" => body,
                    "429" => matches!(
                        id.as_str(),
                        "register" | "login" | "forgot" | "reset" | "change_password"
                    ),
                    _ => id != "health_handler",
                };
                if !include {
                    continue;
                }
                let response = &mut operation["responses"][code];
                *response = json!({"description":message,"content":{"application/json":{"schema":{"$ref":"#/components/schemas/ErrorResponse"}}}});
                if code == "401" {
                    response["headers"] = json!({"WWW-Authenticate":{"schema":{"type":"string","example":"Bearer realm=\"RoomSense\""}}});
                }
                if code == "429" {
                    response["headers"] =
                        json!({"Retry-After":{"schema":{"type":"integer","example":60}}});
                }
            }
        }
    }
    spec
}
