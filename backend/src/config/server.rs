use std::{
    net::{AddrParseError, IpAddr, SocketAddr},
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
    #[error("invalid server port: must be greater than zero")]
    ZeroPort,
}

impl ServerConfig {
    pub fn parse(host: &str, port: &str) -> Result<Self, ServerConfigError> {
        let host = host.parse::<IpAddr>()?;
        let port = port.parse::<u16>()?;

        if port == 0 {
            return Err(ServerConfigError::ZeroPort);
        }

        Ok(Self { host, port })
    }

    pub fn host(&self) -> IpAddr {
        self.host
    }

    pub fn port(&self) -> u16 {
        self.port
    }

    pub fn socket_address(&self) -> SocketAddr {
        SocketAddr::new(self.host, self.port)
    }
}
