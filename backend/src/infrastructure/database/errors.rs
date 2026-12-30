use crate::application::PersistenceError;

/// Discard messages and details: they may contain credentials, bound values or personal data.
pub fn translate(error: sqlx::Error) -> PersistenceError {
    use PersistenceError::*;
    match error {
        sqlx::Error::RowNotFound => NotFound,
        sqlx::Error::PoolClosed
        | sqlx::Error::PoolTimedOut
        | sqlx::Error::Io(_)
        | sqlx::Error::Tls(_)
        | sqlx::Error::WorkerCrashed => Unavailable,
        sqlx::Error::Database(db) => {
            let code = db.code();
            match code.as_deref() {
                Some("23505" | "23P01") => Conflict,
                Some("23503") => InvalidReference,
                Some("23514" | "23502" | "22003") => InvalidInput,
                Some("40P01" | "40001") => Retryable,
                Some("42P01" | "42703" | "3F000") => Incompatible,
                Some("57P01" | "57P02" | "57P03" | "53300" | "57014" | "55P03") => Unavailable,
                Some(state) if state.starts_with("08") => Unavailable,
                _ => Internal,
            }
        }
        _ => Internal,
    }
}

impl From<sqlx::Error> for PersistenceError {
    fn from(error: sqlx::Error) -> Self {
        translate(error)
    }
}
