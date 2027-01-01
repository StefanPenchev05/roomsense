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

#[derive(Debug, thiserror::Error, PartialEq, Eq)]
pub enum AccessError {
    #[error("invalid input")]
    Invalid,
    #[error("invalid credential")]
    Unauthorized,
    #[error("access denied")]
    Forbidden,
    #[error("request budget exhausted")]
    Limited,
    #[error("security dependency unavailable")]
    Unavailable,
    #[error(transparent)]
    Storage(#[from] PersistenceError),
}

pub type AccessResult<T> = std::result::Result<T, AccessError>;
pub type Secret = zeroize::Zeroizing<String>;

#[derive(Clone, Copy)]
pub enum Purpose {
    Session,
    Reset,
    Device,
}

pub struct Issued {
    pub raw: Secret,
    pub digest: [u8; 32],
}

pub trait Tokens: Send + Sync {
    fn issue(&self, purpose: Purpose) -> AccessResult<Issued>;
    fn digest(&self, purpose: Purpose, raw: &str) -> AccessResult<[u8; 32]>;
}
