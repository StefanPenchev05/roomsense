use serde::Serialize;
use std::borrow::Cow;

use axum::{
    Json,
    http::StatusCode,
    response::{IntoResponse, Response},
};

#[derive(Debug)]
pub enum ApiError {
    BadRequest,
    Unauthorized,
    Forbidden,
    NotFound,
    MethodNotAllowed,
    Conflict,
    Internal,
    ServiceUnavailable,
}

#[derive(Serialize)]
struct ErrorResponse {
    error: ErrorBody,
}

#[derive(Serialize)]
struct ErrorBody {
    code: &'static str,
    message: Cow<'static, str>,
}

impl ApiError {
    pub fn status_code(&self) -> StatusCode {
        match self {
            Self::BadRequest => StatusCode::BAD_REQUEST,
            Self::Unauthorized => StatusCode::UNAUTHORIZED,
            Self::Forbidden => StatusCode::FORBIDDEN,
            Self::NotFound => StatusCode::NOT_FOUND,
            Self::MethodNotAllowed => StatusCode::METHOD_NOT_ALLOWED,
            Self::Conflict => StatusCode::CONFLICT,
            Self::Internal => StatusCode::INTERNAL_SERVER_ERROR,
            Self::ServiceUnavailable => StatusCode::SERVICE_UNAVAILABLE,
        }
    }

    pub fn error_code(&self) -> &'static str {
        match self {
            Self::BadRequest => "BAD_REQUEST",
            Self::Unauthorized => "UNAUTHORIZED",
            Self::Forbidden => "FORBIDDEN",
            Self::NotFound => "NOT_FOUND",
            Self::MethodNotAllowed => "METHOD_NOT_ALLOWED",
            Self::Conflict => "CONFLICT",
            Self::Internal => "INTERNAL_SERVER_ERROR",
            Self::ServiceUnavailable => "SERVICE_UNAVAILABLE",
        }
    }

    pub fn public_message(&self) -> &'static str {
        match self {
            Self::BadRequest => "The request was invalid.",
            Self::Unauthorized => "Authentication is required.",
            Self::Forbidden => "You are not allowed to perform this action.",
            Self::NotFound => "The requested resource was not found.",
            Self::MethodNotAllowed => "The HTTP method is not allowed for this resource.",
            Self::Conflict => "The request conflicts with the current state.",
            Self::Internal => "An internal server error occurred.",
            Self::ServiceUnavailable => "The service is temporarily unavailable.",
        }
    }
}

pub async fn not_found_fallback() -> ApiError {
    ApiError::NotFound
}

pub async fn method_not_allowed_fallback() -> ApiError {
    ApiError::MethodNotAllowed
}

impl IntoResponse for ApiError {
    fn into_response(self) -> Response {
        let status = self.status_code();
        let code = self.error_code();
        let message = self.public_message();

        match self {
            Self::Internal => tracing::error!(error_code = %code, "internal API error"),
            Self::ServiceUnavailable => {
                tracing::warn!(error_code = code, "API service unavailable")
            }
            _ => {}
        }

        (
            status,
            Json(ErrorResponse {
                error: ErrorBody {
                    code,
                    message: Cow::Borrowed(message),
                },
            }),
        )
            .into_response()
    }
}
