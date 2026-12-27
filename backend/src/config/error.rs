use std::env;

use super::{InvalidEnvironment, ServerConfigError};

// `thiserror` derives `Display` and `Error`; `#[from]` variants also support `?`.
#[derive(Debug, thiserror::Error)]
pub enum ConfigError {
    #[error("failed to load .env file: {0}")]
    Dotenv(#[from] dotenvy::Error),
    #[error("failed to read {name}: {source}")]
    MissingVariable {
        name: &'static str,
        // Preserve the environment lookup failure in the error source chain.
        #[source]
        source: env::VarError,
    },
    #[error("ROOMSENSE_APP_NAME must not be empty")]
    EmptyAppName,
    #[error("environment configuration: {0}")]
    Environment(#[from] InvalidEnvironment),
    #[error("server configuration: {0}")]
    Server(#[from] ServerConfigError),
}
