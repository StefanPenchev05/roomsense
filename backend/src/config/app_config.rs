use std::env;

use super::{ConfigError, Environment, ServerConfig};

pub struct AppConfig {
    app_name: String,
    environment: Environment,
    server: ServerConfig,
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
            return Err(ConfigError::Dotenv(error));
        }

        let app_name = required_var("ROOMSENSE_APP_NAME")?;
        let environment = required_var("ROOMSENSE_ENVIRONMENT")?;
        let host = required_var("ROOMSENSE_SERVER_HOST")?;
        let port = required_var("ROOMSENSE_SERVER_PORT")?;

        Self::from_values(&app_name, &environment, &host, &port)
    }

    pub fn from_values(
        app_name: &str,
        environment: &str,
        host: &str,
        port: &str,
    ) -> Result<Self, ConfigError> {
        if app_name.trim().is_empty() {
            return Err(ConfigError::EmptyAppName);
        }

        let environment = environment.parse::<Environment>()?;
        let server = ServerConfig::parse(host, port)?;

        Ok(Self {
            app_name: app_name.to_owned(),
            environment,
            server,
        })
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
}
