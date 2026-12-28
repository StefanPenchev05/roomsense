use std::error::Error;

use tracing_subscriber::{EnvFilter, fmt};

use crate::config::{LogFilter, LogFormat, LoggingConfig};

#[derive(Debug, thiserror::Error)]
pub enum TracingInitError {
    #[error("invalid tracing filter: {0}")]
    InvalidFilter(#[from] tracing_subscriber::filter::ParseError),

    #[error("failed to install tracing subscriber: {0}")]
    Subscriber(#[from] Box<dyn Error + Send + Sync>),
}

pub fn init_tracing(config: &LoggingConfig) -> Result<(), TracingInitError> {
    let defualt_level = match config.filter() {
        LogFilter::Error => "error",
        LogFilter::Warn => "warn",
        LogFilter::Info => "info",
        LogFilter::Debug => "debug",
        LogFilter::Trace => "trace",
    };

    let filter =
        EnvFilter::try_from_default_env().or_else(|_| EnvFilter::try_new(defualt_level))?;

    match config.format() {
        LogFormat::Default => fmt().with_env_filter(filter).try_init()?,
        LogFormat::Compact => fmt().with_env_filter(filter).compact().try_init()?,
        LogFormat::Pretty => fmt().with_env_filter(filter).pretty().try_init()?,
        LogFormat::Json => fmt().with_env_filter(filter).json().try_init()?,
    }

    Ok(())
}
