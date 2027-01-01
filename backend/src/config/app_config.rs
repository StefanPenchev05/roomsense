use std::env;

use crate::config::{DatabaseConfig, LoggingConfig};

use super::{AuthConfig, ConfigError, Environment, ServerConfig};

pub struct AppConfig {
    app_name: String,
    environment: Environment,
    server: ServerConfig,
    logging: LoggingConfig,
    database: Option<DatabaseConfig>,
    auth: AuthConfig,
}

fn required_var(name: &'static str) -> Result<String, ConfigError> {
    match env::var(name) {
        Ok(value) => Ok(value),
        Err(env::VarError::NotPresent) => Err(ConfigError::MissingVariable { name }),
        Err(source @ env::VarError::NotUnicode(_)) => {
            Err(ConfigError::InvalidUnicode { name, source })
        }
    }
}

impl AppConfig {
    pub fn load() -> Result<Self, ConfigError> {
        if let Err(error) = dotenvy::dotenv()
            && !error.not_found()
        {
            return Err(ConfigError::Dotenv);
        }

        let app_name = required_var("ROOMSENSE_APP_NAME")?;
        let environment = required_var("ROOMSENSE_ENVIRONMENT")?;
        let host = required_var("ROOMSENSE_SERVER_HOST")?;
        let port = required_var("ROOMSENSE_SERVER_PORT")?;
        let log_filter = required_var("ROOMSENSE_LOG_FILTER")?;
        let log_format = required_var("ROOMSENSE_LOG_FORMAT")?;

        let mut config = Self::from_values(
            &app_name,
            &environment,
            &host,
            &port,
            &log_filter,
            &log_format,
        )?;
        config.database = DatabaseConfig::load(config.environment)?;
        config.auth = AuthConfig::load(config.environment)?;
        Ok(config)
    }

    pub fn with_database(mut self, database: DatabaseConfig) -> Self {
        self.database = Some(database);
        self
    }

    pub fn database(&self) -> Option<&DatabaseConfig> {
        self.database.as_ref()
    }

    pub fn from_values(
        app_name: &str,
        environment: &str,
        host: &str,
        port: &str,
        log_filter: &str,
        log_format: &str,
    ) -> Result<Self, ConfigError> {
        if app_name.trim().is_empty() {
            return Err(ConfigError::EmptyAppName);
        }

        let environment = environment.parse::<Environment>()?;
        let server = ServerConfig::parse(host, port)?;

        let logging = LoggingConfig::from_values(log_filter, log_format)?;

        Ok(Self {
            app_name: app_name.to_owned(),
            environment,
            server,
            logging,
            database: None,
            auth: AuthConfig::defaults(environment),
        })
    }

    pub fn auth(&self) -> &AuthConfig {
        &self.auth
    }

    pub fn app_name(&self) -> &str {
        &self.app_name
    }

    pub fn environment(&self) -> Environment {
        self.environment
    }

    pub fn server(&self) -> &ServerConfig {
        &self.server
    }

    pub fn logging(&self) -> &LoggingConfig {
        &self.logging
    }
}
