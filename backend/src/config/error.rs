use std::{env, error::Error, fmt};

use super::{InvalidEnvironment, ServerConfigError};

#[derive(Debug)]
pub enum ConfigError {
    Dotenv(dotenvy::Error),
    MissingVariable {
        name: &'static str,
        source: env::VarError,
    },
    EmptyAppName,
    Environment(InvalidEnvironment),
    Server(ServerConfigError),
}

impl fmt::Display for ConfigError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Dotenv(error) => write!(f, "failed to load .env file: {error}"),
            Self::MissingVariable { name, source } => {
                write!(f, "failed to read {name}: {source}")
            }
            Self::EmptyAppName => f.write_str("ROOMSENSE_APP_NAME must not be empty"),
            Self::Environment(error) => write!(f, "environment configuration: {error}"),
            Self::Server(error) => write!(f, "server configuration: {error}"),
        }
    }
}

impl Error for ConfigError {
    fn source(&self) -> Option<&(dyn Error + 'static)> {
        match self {
            Self::Dotenv(error) => Some(error),
            Self::MissingVariable { source, .. } => Some(source),
            Self::EmptyAppName => None,
            Self::Environment(error) => Some(error),
            Self::Server(error) => Some(error),
        }
    }
}

impl From<InvalidEnvironment> for ConfigError {
    fn from(error: InvalidEnvironment) -> Self {
        Self::Environment(error)
    }
}

impl From<ServerConfigError> for ConfigError {
    fn from(error: ServerConfigError) -> Self {
        Self::Server(error)
    }
}
