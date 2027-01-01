//! API errors returned by handlers and router fallbacks.
//!
//! Return an [`ApiError`] directly or use it as the error type in a handler's
//! `Result`. Axum converts it into the corresponding HTTP status and a JSON
//! response shaped like `{"error":{"code":"...","message":"..."}}`.
//!
//! ```rust
//! use axum::Json;
//! use roomsense_backend::api::error::ApiError;
//!
//! async fn create_widget() -> Result<Json<&'static str>, ApiError> {
//!     Err(ApiError::BadRequest)
//! }
//! ```
//!
//! Register the fallback handlers after routes. Each nested router needs its
//! own fallback so unmatched paths and unsupported methods inside that router
//! use the same JSON error format.
//!
//! ```ignore
//! Router::new()
//!     .route("/", get(handler))
//!     .fallback(not_found_fallback)
//!     .method_not_allowed_fallback(method_not_allowed_fallback);
//! ```
//!
//! Keep detailed internal causes in server logs; public messages must remain
//! safe to return to clients.

use serde::Serialize;
use std::borrow::Cow;

use axum::{
    Json,
    http::{HeaderValue, StatusCode, header},
    response::{IntoResponse, Response},
};

/// A safe, client-facing API error mapped to an HTTP status and JSON body.
#[derive(Debug)]
pub enum ApiError {
    BadRequest,
    Invalid,
    TooLarge,
    Limited,
    Unauthorized,
    Forbidden,
    NotFound,
    MethodNotAllowed,
    Conflict,
    Internal(anyhow::Error),
    ServiceUnavailable(anyhow::Error),
}

/// Stable JSON envelope used by API errors and router fallbacks.
#[derive(Serialize, utoipa::ToSchema)]
pub(super) struct ErrorResponse {
    error: ErrorBody,
}

#[derive(Serialize, utoipa::ToSchema)]
pub(super) struct ErrorBody {
    code: &'static str,
    #[schema(value_type=String)]
    message: Cow<'static, str>,
}

impl ApiError {
    /// Return the HTTP status associated with this error.
    pub fn status_code(&self) -> StatusCode {
        match self {
            Self::BadRequest => StatusCode::BAD_REQUEST,
            Self::Invalid => StatusCode::UNPROCESSABLE_ENTITY,
            Self::TooLarge => StatusCode::PAYLOAD_TOO_LARGE,
            Self::Limited => StatusCode::TOO_MANY_REQUESTS,
            Self::Unauthorized => StatusCode::UNAUTHORIZED,
            Self::Forbidden => StatusCode::FORBIDDEN,
            Self::NotFound => StatusCode::NOT_FOUND,
            Self::MethodNotAllowed => StatusCode::METHOD_NOT_ALLOWED,
            Self::Conflict => StatusCode::CONFLICT,
            Self::Internal(_) => StatusCode::INTERNAL_SERVER_ERROR,
            Self::ServiceUnavailable(_) => StatusCode::SERVICE_UNAVAILABLE,
        }
    }

    /// Return the stable machine-readable code included in the JSON response.
    pub fn error_code(&self) -> &'static str {
        match self {
            Self::BadRequest => "BAD_REQUEST",
            Self::Invalid => "VALIDATION_FAILED",
            Self::TooLarge => "PAYLOAD_TOO_LARGE",
            Self::Limited => "RATE_LIMITED",
            Self::Unauthorized => "UNAUTHORIZED",
            Self::Forbidden => "FORBIDDEN",
            Self::NotFound => "NOT_FOUND",
            Self::MethodNotAllowed => "METHOD_NOT_ALLOWED",
            Self::Conflict => "CONFLICT",
            Self::Internal(_) => "INTERNAL_SERVER_ERROR",
            Self::ServiceUnavailable(_) => "SERVICE_UNAVAILABLE",
        }
    }

    /// Return a safe message for clients; do not include internal error details.
    pub fn public_message(&self) -> &'static str {
        match self {
            Self::BadRequest => "The request was invalid.",
            Self::Invalid => "The supplied values are invalid.",
            Self::TooLarge => "The request body is too large.",
            Self::Limited => "Too many requests. Try again later.",
            Self::Unauthorized => "Authentication is required.",
            Self::Forbidden => "You are not allowed to perform this action.",
            Self::NotFound => "The requested resource was not found.",
            Self::MethodNotAllowed => "The HTTP method is not allowed for this resource.",
            Self::Conflict => "The request conflicts with the current state.",
            Self::Internal(_) => "An internal server error occurred.",
            Self::ServiceUnavailable(_) => "The service is temporarily unavailable.",
        }
    }

    /// Create an internal error while retaining its private diagnostic cause.
    pub fn internal(error: impl Into<anyhow::Error>) -> Self {
        Self::Internal(error.into())
    }

    /// Create an unavailable error while retaining its private diagnostic cause.
    pub fn service_unavailable(error: impl Into<anyhow::Error>) -> Self {
        Self::ServiceUnavailable(error.into())
    }
}

/// Use with [`axum::Router::fallback`] for paths that do not match a route.
pub async fn not_found_fallback() -> ApiError {
    ApiError::NotFound
}

/// Use with [`axum::Router::method_not_allowed_fallback`] for unsupported methods.
pub async fn method_not_allowed_fallback() -> ApiError {
    ApiError::MethodNotAllowed
}

impl IntoResponse for ApiError {
    fn into_response(self) -> Response {
        let status = self.status_code();
        let code = self.error_code();
        let message = self.public_message();

        // Log server-side failures without exposing internal diagnostics in the response.
        match self {
            Self::Internal(error) => {
                tracing::error!(error_code = %code, error = %format!("{error:#}"), "internal API error")
            }
            Self::ServiceUnavailable(error) => {
                tracing::warn!(error_code = code, error = %format!("{error:#}"), "API service unavailable")
            }
            _ => {}
        }

        let mut response = (
            status,
            Json(ErrorResponse {
                error: ErrorBody {
                    code,
                    message: Cow::Borrowed(message),
                },
            }),
        )
            .into_response();
        if status == StatusCode::UNAUTHORIZED {
            response.headers_mut().insert(
                header::WWW_AUTHENTICATE,
                HeaderValue::from_static("Bearer realm=\"RoomSense\""),
            );
        }
        if status == StatusCode::TOO_MANY_REQUESTS {
            response
                .headers_mut()
                .insert(header::RETRY_AFTER, HeaderValue::from_static("60"));
        }
        response
    }
}

impl From<crate::application::PersistenceError> for ApiError {
    fn from(error: crate::application::PersistenceError) -> Self {
        use crate::application::PersistenceError::*;
        match error {
            NotFound => Self::NotFound,
            Conflict => Self::Conflict,
            InvalidInput | InvalidReference => Self::BadRequest,
            Unavailable | Incompatible | Retryable => Self::service_unavailable(error),
            Internal => Self::internal(error),
        }
    }
}

impl From<crate::application::AccessError> for ApiError {
    fn from(error: crate::application::AccessError) -> Self {
        use crate::application::AccessError::*;
        match error {
            Invalid => Self::Invalid,
            Unauthorized => Self::Unauthorized,
            Forbidden => Self::Forbidden,
            Limited => Self::Limited,
            Unavailable => Self::service_unavailable(error),
            Storage(e) => e.into(),
        }
    }
}
