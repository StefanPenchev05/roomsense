use std::{
    error::Error,
    fmt,
    net::{AddrParseError, IpAddr},
    num::ParseIntError,
};

pub struct ServerConfig {
    host: IpAddr,
    port: u16,
}

#[derive(Debug)]
pub enum ServerConfigError {
    InvalidHost(AddrParseError),
    InvalidPort(ParseIntError),
}

impl fmt::Display for ServerConfigError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::InvalidHost(error) => write!(f, "invalid server host: {error}"),
            Self::InvalidPort(error) => write!(f, "invalid server port: {error}"),
        }
    }
}

impl Error for ServerConfigError {
    fn source(&self) -> Option<&(dyn Error + 'static)> {
        match self {
            Self::InvalidHost(error) => Some(error),
            Self::InvalidPort(error) => Some(error),
        }
    }
}

impl ServerConfig {
    pub fn parse(host: &str, port: &str) -> Result<Self, ServerConfigError> {
        let host = host.parse().map_err(ServerConfigError::InvalidHost)?;
        let port = port.parse().map_err(ServerConfigError::InvalidPort)?;

        Ok(Self { host, port })
    }

    pub fn host(&self) -> IpAddr {
        self.host
    }

    pub fn port(&self) -> u16 {
        self.port
    }
}
