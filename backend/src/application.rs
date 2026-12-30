//! Shared failure vocabulary at the application boundary. Never carry driver details.
#[derive(Debug, Clone, Copy, PartialEq, Eq, thiserror::Error)]
pub enum PersistenceError {
    #[error("invalid input")]
    InvalidInput,
    #[error("record not found")]
    NotFound,
    #[error("record conflicts with current state")]
    Conflict,
    #[error("related record does not exist")]
    InvalidReference,
    #[error("transaction aborted due to concurrent changes")]
    Retryable,
    #[error("database unavailable")]
    Unavailable,
    #[error("database schema is incompatible")]
    Incompatible,
    #[error("unexpected persistence failure")]
    Internal,
}

pub type Result<T> = std::result::Result<T, PersistenceError>;
