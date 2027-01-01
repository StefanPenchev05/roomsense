use std::env;

use super::{InvalidEnvironment, LoggingConfigError, ServerConfigError};

// `thiserror` derives `Display` and `Error`; `#[from]` variants also support `?`.
#[derive(Debug, thiserror::Error)]
pub enum ConfigError {
    #[error("failed to load .env file")]
    Dotenv,
    #[error("invalid identity configuration in {0}")]
    Auth(&'static str),
    #[error("invalid PostgreSQL configuration in {0}")]
    Database(&'static str),
    #[error("required environment variable {name} is missing")]
    MissingVariable {
        // Preserve the environment lookup failure in the error source chain.
        name: &'static str,
    },

    #[error("environment variable {name} is not valid Unicode")]
    InvalidUnicode {
        name: &'static str,
        #[source]
        source: env::VarError,
    },
    #[error("ROOMSENSE_APP_NAME must not be empty")]
    EmptyAppName,
    #[error("environment configuration: {0}")]
    Environment(#[from] InvalidEnvironment),
    #[error("server configuration: {0}")]
    Server(#[from] ServerConfigError),
    #[error("logging configuration: {0}")]
    Logging(#[from] LoggingConfigError),
}
