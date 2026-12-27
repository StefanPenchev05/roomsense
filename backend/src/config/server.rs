use std::{
    net::{AddrParseError, IpAddr},
    num::ParseIntError,
};

pub struct ServerConfig {
    host: IpAddr,
    port: u16,
}

// `#[from]` lets parse errors convert into these variants through `?`.
#[derive(Debug, thiserror::Error)]
pub enum ServerConfigError {
    #[error("invalid server host: {0}")]
    InvalidHost(#[from] AddrParseError),
    #[error("invalid server port: {0}")]
    InvalidPort(#[from] ParseIntError),
}

impl ServerConfig {
    pub fn parse(host: &str, port: &str) -> Result<Self, ServerConfigError> {
        let host = host.parse::<IpAddr>()?;
        let port = port.parse::<u16>()?;

        Ok(Self { host, port })
    }

    pub fn host(&self) -> IpAddr {
        self.host
    }

    pub fn port(&self) -> u16 {
        self.port
    }
}
