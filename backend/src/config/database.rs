use std::{env, time::Duration};

use super::{ConfigError, Environment};

/// Deliberately has no Debug or Serialize implementation. Never echo connection strings.
pub struct DatabaseConfig {
    pub(crate) url: String,
    pub(crate) min_connections: u32,
    pub(crate) max_connections: u32,
    pub(crate) acquire_timeout: Duration,
    pub(crate) idle_timeout: Duration,
    pub(crate) max_lifetime: Duration,
}

const URL: &str = "ROOMSENSE_DATABASE_URL";
const MIN: &str = "ROOMSENSE_DATABASE_MIN_CONNECTIONS";
const MAX: &str = "ROOMSENSE_DATABASE_MAX_CONNECTIONS";
const ACQUIRE: &str = "ROOMSENSE_DATABASE_ACQUIRE_TIMEOUT_MS";
const IDLE: &str = "ROOMSENSE_DATABASE_IDLE_TIMEOUT_SECS";
const LIFETIME: &str = "ROOMSENSE_DATABASE_MAX_LIFETIME_SECS";

impl DatabaseConfig {
    pub(super) fn load(environment: Environment) -> Result<Option<Self>, ConfigError> {
        Self::from_lookup(environment, |name| match env::var(name) {
            Ok(value) => Ok(Some(value)),
            Err(env::VarError::NotPresent) => Ok(None),
            Err(_) => Err(ConfigError::Database(name)),
        })
    }

    pub fn from_lookup(
        environment: Environment,
        lookup: impl Fn(&'static str) -> Result<Option<String>, ConfigError>,
    ) -> Result<Option<Self>, ConfigError> {
        let Some(url) = lookup(URL)? else {
            if environment == Environment::Production {
                return Err(ConfigError::MissingVariable { name: URL });
            }
            return Ok(None);
        };
        let parsed = url::Url::parse(&url).map_err(|_| ConfigError::Database(URL))?;
        if !matches!(parsed.scheme(), "postgres" | "postgresql")
            || parsed.host_str().is_none()
            || parsed.path().trim_matches('/').is_empty()
            || parsed.fragment().is_some()
            || parsed.port() == Some(0)
        {
            return Err(ConfigError::Database(URL));
        }
        let number = |name, default: u32| -> Result<u32, ConfigError> {
            match lookup(name)? {
                Some(raw) => raw.parse().map_err(|_| ConfigError::Database(name)),
                None => Ok(default),
            }
        };
        let min_connections = number(MIN, 1)?;
        let max_connections = number(MAX, 5)?;
        if max_connections == 0 || min_connections > max_connections {
            return Err(ConfigError::Database(MAX));
        }
        let positive = |name, default| {
            let value = number(name, default)?;
            if value == 0 {
                return Err(ConfigError::Database(name));
            }
            Ok(u64::from(value))
        };
        Ok(Some(Self {
            url,
            min_connections,
            max_connections,
            acquire_timeout: Duration::from_millis(positive(ACQUIRE, 2000)?),
            idle_timeout: Duration::from_secs(positive(IDLE, 300)?),
            max_lifetime: Duration::from_secs(positive(LIFETIME, 1800)?),
        }))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn production_requires_a_url_and_invalid_values_are_redacted() {
        assert!(DatabaseConfig::from_lookup(Environment::Production, |_| Ok(None)).is_err());
        assert!(
            DatabaseConfig::from_lookup(Environment::Test, |_| Ok(None))
                .unwrap()
                .is_none()
        );
        for (key, bad) in [
            (URL, "secret"),
            (MIN, "6"),
            (MAX, "0"),
            (ACQUIRE, "-1"),
            (IDLE, "0"),
            (LIFETIME, "0"),
        ] {
            let error = DatabaseConfig::from_lookup(Environment::Production, |name| {
                Ok(if name == key {
                    Some(bad.into())
                } else if name == URL {
                    Some("postgres://user:secret@localhost/test".into())
                } else {
                    None
                })
            })
            .err()
            .unwrap();
            assert!(!format!("{error:?} {error}").contains("secret"));
        }
    }

    #[test]
    fn pool_defaults_are_bounded() {
        let cfg = DatabaseConfig::from_lookup(Environment::Production, |key| {
            Ok((key == URL).then(|| "postgres://localhost/test".into()))
        })
        .unwrap()
        .unwrap();
        assert_eq!((cfg.min_connections, cfg.max_connections), (1, 5));
        assert_eq!(cfg.acquire_timeout, Duration::from_secs(2));
        assert_eq!(cfg.idle_timeout, Duration::from_secs(300));
        assert_eq!(cfg.max_lifetime, Duration::from_secs(1800));
    }
}
