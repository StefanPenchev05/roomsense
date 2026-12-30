use std::{env::VarError, error::Error};

use tracing_subscriber::{EnvFilter, fmt};

use crate::config::{LogFilter, LogFormat, LoggingConfig};

#[derive(Debug, thiserror::Error)]
pub enum TracingInitError {
    #[error("invalid tracing filter: {0}")]
    InvalidFilter(#[from] tracing_subscriber::filter::ParseError),

    #[error("invalid RUST_LOG environment variable: {0}")]
    InvalidRustLog(#[from] VarError),

    #[error("failed to install tracing subscriber: {0}")]
    Subscriber(#[from] Box<dyn Error + Send + Sync>),
}

pub fn init_tracing(config: &LoggingConfig) -> Result<(), TracingInitError> {
    let default_level = match config.filter() {
        LogFilter::Error => "error",
        LogFilter::Warn => "warn",
        LogFilter::Info => "info",
        LogFilter::Debug => "debug",
        LogFilter::Trace => "trace",
    };

    let rust_log = match std::env::var("RUST_LOG") {
        Ok(filter) => Some(filter),
        Err(VarError::NotPresent) => None,
        Err(error) => return Err(error.into()),
    };
    let filter = build_filter(default_level, rust_log.as_deref())?;

    match config.format() {
        LogFormat::Default => fmt().with_env_filter(filter).try_init()?,
        LogFormat::Compact => fmt().with_env_filter(filter).compact().try_init()?,
        LogFormat::Pretty => fmt().with_env_filter(filter).pretty().try_init()?,
        LogFormat::Json => fmt().with_env_filter(filter).json().try_init()?,
    }

    Ok(())
}

fn build_filter(
    default_level: &str,
    rust_log: Option<&str>,
) -> Result<EnvFilter, tracing_subscriber::filter::ParseError> {
    EnvFilter::try_new(rust_log.unwrap_or(default_level))
}

#[cfg(test)]
mod tests {
    use super::build_filter;

    #[test]
    fn configured_level_is_used_when_rust_log_is_absent() {
        let filter = build_filter("warn", None).expect("configured filter should be valid");

        assert_eq!(filter.to_string(), "warn");
    }

    #[test]
    fn invalid_rust_log_filter_is_not_replaced_by_the_configured_level() {
        assert!(build_filter("info", Some("roomsense_backend=not-a-level")).is_err());
    }
}
