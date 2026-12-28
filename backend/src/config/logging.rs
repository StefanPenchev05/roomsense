use std::str::FromStr;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum LogFilter {
    Info,
    Error,
    Warn,
    Debug,
    Trace,
}

#[derive(Debug, thiserror::Error, PartialEq, Eq)]
#[error("invalid log filter '{value}'; expected error, warn, info, debug, or trace")]
pub struct InvalidLogFilter {
    pub value: String,
}

impl FromStr for LogFilter {
    type Err = InvalidLogFilter;

    fn from_str(value: &str) -> Result<Self, Self::Err> {
        match value {
            "error" => Ok(Self::Error),
            "warn" => Ok(Self::Warn),
            "info" => Ok(Self::Info),
            "debug" => Ok(Self::Debug),
            "trace" => Ok(Self::Trace),
            _ => Err(InvalidLogFilter {
                value: value.to_owned(),
            }),
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum LogFormat {
    Default,
    Compact,
    Pretty,
    Json,
}

#[derive(Debug, thiserror::Error, PartialEq, Eq)]
#[error("invalid log format '{value}'; expected default, compact, pretty, or json")]
pub struct InvalidLogFormat {
    pub value: String,
}

impl FromStr for LogFormat {
    type Err = InvalidLogFormat;

    fn from_str(value: &str) -> Result<Self, Self::Err> {
        match value {
            "default" => Ok(Self::Default),
            "compact" => Ok(Self::Compact),
            "pretty" => Ok(Self::Pretty),
            "json" => Ok(Self::Json),
            _ => Err(InvalidLogFormat {
                value: value.to_owned(),
            }),
        }
    }
}

#[derive(Debug, thiserror::Error)]
pub enum LoggingConfigError {
    #[error(transparent)]
    Filter(#[from] InvalidLogFilter),
    #[error(transparent)]
    Format(#[from] InvalidLogFormat),
}
pub struct LoggingConfig {
    filter: LogFilter,
    format: LogFormat,
}

impl LoggingConfig {
    pub fn from_values(filter: &str, format: &str) -> Result<Self, LoggingConfigError> {
        Ok(Self {
            filter: filter.parse::<LogFilter>()?,
            format: format.parse::<LogFormat>()?,
        })
    }

    pub fn filter(&self) -> LogFilter {
        self.filter
    }

    pub fn format(&self) -> LogFormat {
        self.format
    }
}
