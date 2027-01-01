use std::env::VarError;

use tracing_subscriber::{EnvFilter, filter::filter_fn, fmt, prelude::*};

use crate::config::{LogFilter, LogFormat, LoggingConfig};

#[derive(Debug, thiserror::Error)]
pub enum TracingInitError {
    #[error("invalid tracing filter: {0}")]
    InvalidFilter(#[from] tracing_subscriber::filter::ParseError),

    #[error("invalid RUST_LOG environment variable: {0}")]
    InvalidRustLog(#[from] VarError),

    #[error("failed to install tracing subscriber: {0}")]
    Subscriber(#[from] tracing_subscriber::util::TryInitError),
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

    // Driver diagnostics may contain connection options or server-supplied values.
    let subscriber = tracing_subscriber::registry()
        .with(filter)
        .with(filter_fn(|metadata| {
            !["sqlx", "axum::rejection", "hyper", "h2"]
                .iter()
                .any(|prefix| metadata.target().starts_with(prefix))
        }));
    match config.format() {
        LogFormat::Default => subscriber.with(fmt::layer()).try_init()?,
        LogFormat::Compact => subscriber.with(fmt::layer().compact()).try_init()?,
        LogFormat::Pretty => subscriber.with(fmt::layer().pretty()).try_init()?,
        LogFormat::Json => subscriber.with(fmt::layer().json()).try_init()?,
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
