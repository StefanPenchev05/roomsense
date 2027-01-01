use super::{ConfigError, Environment};
use std::env;
use url::Url;

#[derive(Clone, Copy)]
pub struct HashCost {
    pub(crate) memory: u32,
    pub(crate) iterations: u32,
    pub(crate) lanes: u32,
    pub(crate) concurrency: u32,
}

#[derive(Clone)]
pub struct AuthConfig {
    pub(crate) cost: HashCost,
    pub(crate) min_length: u32,
    pub(crate) session_secs: u32,
    pub(crate) activity_secs: u32,
    pub(crate) cleanup_secs: u32,
    pub(crate) max_sessions: u32,
    pub(crate) reset_secs: u32,
    pub(crate) login_limit: u32,
    pub(crate) reset_limit: u32,
    pub(crate) device_limit: u32,
    pub(crate) reset_page: Option<Url>,
}

impl AuthConfig {
    pub(super) fn load(env: Environment) -> Result<Self, ConfigError> {
        Self::parse(env, |key| match env::var(key) {
            Ok(raw) => Ok(Some(raw)),
            Err(env::VarError::NotPresent) => Ok(None),
            Err(_) => Err(ConfigError::Auth(key)),
        })
    }

    pub(crate) fn defaults(env: Environment) -> Self {
        Self::parse(env, |_| Ok(None)).expect("valid built-in security policy")
    }

    fn parse(
        env: Environment,
        get: impl Fn(&'static str) -> Result<Option<String>, ConfigError>,
    ) -> Result<Self, ConfigError> {
        let number = |key, default, min, max| {
            let n = get(key)?
                .map(|s| s.parse::<u32>().map_err(|_| ConfigError::Auth(key)))
                .transpose()?
                .unwrap_or(default);
            if !(min..=max).contains(&n) {
                return Err(ConfigError::Auth(key));
            }
            Ok(n)
        };
        let session_secs = number("ROOMSENSE_AUTH_SESSION_SECS", 86400, 300, 2592000)?;
        let provider = "ROOMSENSE_EMAIL_PROVIDER";
        let base = "ROOMSENSE_PASSWORD_RESET_BASE_URL";
        let reset_page = match (get(provider)?.as_deref(), env) {
            (None | Some("disabled"), Environment::Test) => {
                Some(Url::parse("https://example.test/reset").unwrap())
            }
            (None | Some("disabled"), _) => None,
            (Some("capture"), Environment::Development) if cfg!(unix) => {
                let url = Url::parse(&get(base)?.ok_or(ConfigError::Auth(base))?)
                    .map_err(|_| ConfigError::Auth(base))?;
                if url.scheme() != "https"
                    || url.host_str().is_none()
                    || !url.username().is_empty()
                    || url.password().is_some()
                    || url.query().is_some()
                    || url.fragment().is_some()
                {
                    return Err(ConfigError::Auth(base));
                }
                Some(url)
            }
            _ => return Err(ConfigError::Auth(provider)),
        };
        Ok(Self {
            cost: HashCost {
                memory: number("ROOMSENSE_AUTH_ARGON2_MEMORY_KIB", 19456, 19456, 65536)?,
                iterations: number("ROOMSENSE_AUTH_ARGON2_ITERATIONS", 2, 2, 6)?,
                lanes: number("ROOMSENSE_AUTH_ARGON2_PARALLELISM", 1, 1, 4)?,
                concurrency: number("ROOMSENSE_AUTH_HASH_MAX_CONCURRENCY", 2, 1, 2)?,
            },
            min_length: number("ROOMSENSE_AUTH_PASSWORD_MIN_LENGTH", 15, 15, 64)?,
            session_secs,
            activity_secs: number("ROOMSENSE_AUTH_ACTIVITY_SECS", 300, 60, session_secs)?,
            cleanup_secs: number("ROOMSENSE_AUTH_CLEANUP_SECS", 3600, 60, 86400)?,
            max_sessions: number("ROOMSENSE_AUTH_MAX_SESSIONS", 10, 1, 50)?,
            reset_secs: number("ROOMSENSE_AUTH_RESET_SECS", 900, 60, 3600)?,
            login_limit: number("ROOMSENSE_AUTH_LOGIN_LIMIT", 10, 1, 30)?,
            reset_limit: number("ROOMSENSE_AUTH_RESET_LIMIT", 3, 1, 10)?,
            device_limit: number("ROOMSENSE_AUTH_DEVICE_LIMIT", 120, 1, 600)?,
            reset_page,
        })
    }

    pub fn cleanup_interval(&self) -> std::time::Duration {
        std::time::Duration::from_secs(self.cleanup_secs.into())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn production_rejects_capture_and_out_of_budget_values() {
        for (k, v) in [
            ("ROOMSENSE_EMAIL_PROVIDER", "capture"),
            ("ROOMSENSE_AUTH_ARGON2_MEMORY_KIB", "19455"),
            ("ROOMSENSE_AUTH_ARGON2_ITERATIONS", "1"),
            ("ROOMSENSE_AUTH_ARGON2_PARALLELISM", "0"),
            ("ROOMSENSE_AUTH_HASH_MAX_CONCURRENCY", "3"),
            ("ROOMSENSE_AUTH_SESSION_SECS", "0"),
            ("ROOMSENSE_AUTH_PASSWORD_MIN_LENGTH", "8"),
            ("ROOMSENSE_AUTH_LOGIN_LIMIT", "0"),
        ] {
            assert!(
                AuthConfig::parse(Environment::Production, |key| Ok(
                    (key == k).then(|| v.into())
                ))
                .is_err()
            );
        }
    }
    #[test]
    fn links_require_a_trusted_https_page() {
        for url in [
            "http://a.test/reset",
            "https://u@a.test",
            "https://a.test/?x",
            "https://a.test/#x",
        ] {
            assert!(
                AuthConfig::parse(Environment::Development, |key| Ok(match key {
                    "ROOMSENSE_EMAIL_PROVIDER" => Some("capture".into()),
                    "ROOMSENSE_PASSWORD_RESET_BASE_URL" => Some(url.into()),
                    _ => None,
                }))
                .is_err()
            );
        }
    }
}
