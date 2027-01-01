//! The two bearer types share transport parsing only.
use super::error::ApiError;
use crate::{
    domains::{devices::domain::DevicePrincipal, identity::domain::Principal},
    state::AppState,
};
use axum::{
    Json,
    extract::{FromRequest, FromRequestParts, Path, Request},
    http::{HeaderValue, StatusCode, header, request::Parts},
    middleware::Next,
    response::{IntoResponse, Response},
};
use serde::de::DeserializeOwned;
use std::time::Duration;

pub struct AuthenticatedUser(pub Principal);
pub struct AuthenticatedDevice(pub DevicePrincipal);

fn bearer(parts: &Parts) -> Result<&str, ApiError> {
    let mut headers = parts.headers.get_all(header::AUTHORIZATION).iter();
    let (scheme, credential) = headers
        .next()
        .and_then(|v| v.to_str().ok())
        .and_then(|v| v.split_once(' '))
        .ok_or(ApiError::Unauthorized)?;
    if headers.next().is_some()
        || !scheme.eq_ignore_ascii_case("Bearer")
        || credential.len() != 47
        || credential.contains(char::is_whitespace)
    {
        return Err(ApiError::Unauthorized);
    }
    Ok(credential)
}

impl FromRequestParts<AppState> for AuthenticatedUser {
    type Rejection = ApiError;
    async fn from_request_parts(parts: &mut Parts, state: &AppState) -> Result<Self, ApiError> {
        let token = bearer(parts)?;
        Ok(Self(state.services()?.identity.authenticate(token).await?))
    }
}

impl FromRequestParts<AppState> for AuthenticatedDevice {
    type Rejection = ApiError;
    async fn from_request_parts(parts: &mut Parts, state: &AppState) -> Result<Self, ApiError> {
        let token = bearer(parts)?;
        Ok(Self(state.services()?.devices.authenticate(token).await?))
    }
}

pub(super) struct Input<T>(pub T);
impl<T: DeserializeOwned + Send> FromRequest<AppState> for Input<T> {
    type Rejection = ApiError;
    async fn from_request(req: Request, state: &AppState) -> Result<Self, ApiError> {
        Json::<T>::from_request(req, state)
            .await
            .map(|Json(v)| Self(v))
            .map_err(|e| match e.status() {
                StatusCode::UNPROCESSABLE_ENTITY => ApiError::Invalid,
                StatusCode::PAYLOAD_TOO_LARGE => ApiError::TooLarge,
                _ => ApiError::BadRequest,
            })
    }
}
pub(super) struct Id<T>(pub T);
impl<T: DeserializeOwned + Send> FromRequestParts<AppState> for Id<T> {
    type Rejection = ApiError;
    async fn from_request_parts(parts: &mut Parts, state: &AppState) -> Result<Self, ApiError> {
        Path::<T>::from_request_parts(parts, state)
            .await
            .map(|Path(v)| Self(v))
            .map_err(|_| ApiError::BadRequest)
    }
}

pub(super) async fn protect(mut request: Request, next: Next) -> Response {
    if let Some(value) = request.headers_mut().get_mut(header::AUTHORIZATION) {
        value.set_sensitive(true);
    }
    let mut response = tokio::time::timeout(Duration::from_secs(20), next.run(request))
        .await
        .unwrap_or_else(|_| {
            ApiError::service_unavailable(anyhow::anyhow!("identity request timeout"))
                .into_response()
        });
    response
        .headers_mut()
        .insert(header::CACHE_CONTROL, HeaderValue::from_static("no-store"));
    match response.status() {
        StatusCode::UNAUTHORIZED => tracing::warn!("authentication failed"),
        StatusCode::TOO_MANY_REQUESTS => tracing::warn!("identity budget exhausted"),
        _ => {}
    }
    response
}
