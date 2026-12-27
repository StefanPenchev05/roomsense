use std::env;

use super::{ ConfigError, Environment, ServerConfig };

pub struct AppConfig {
    app_name: String,
    environment: Environment,
    server: ServerConfig,
}

fn required_var(name: &'static str) -> Result<String, ConfigError> {
    env::var(name).map_err(|source| ConfigError::MissingVariable { name, source })
}

impl AppConfig {
    pub fn load() -> Result<Self, ConfigError> {
        if let Err(error) = dotenvy::dotenv() {
            if !error.not_found() {
                return Err(ConfigError::Dotenv(error));
            }
        }

        let app_name = required_var("ROOMSENSE_APP_NAME")?;
        let environment = required_var("ROOMSENSE_ENVIRONMENT")?.parse::<Environment>()?;
        let host = required_var("ROOMSENSE_SERVER_HOST")?;
        let port = required_var("ROOMSENSE_SERVER_PORT")?;
        let server = ServerConfig::parse(&host, &port)?;

        Ok(Self {
            app_name,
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
