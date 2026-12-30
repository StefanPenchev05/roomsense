use roomsense_backend::config::{
    AppConfig, ConfigError, Environment, LoggingConfigError, ServerConfig, ServerConfigError,
};

#[test]
fn environment_values_parse_and_display() {
    for (raw, expected) in [
        ("development", Environment::Development),
        ("test", Environment::Test),
        ("production", Environment::Production),
    ] {
        let parsed = raw.parse::<Environment>().expect("valid environment");

        assert_eq!(parsed, expected);
        assert_eq!(parsed.to_string(), raw);
    }
}

#[test]
fn invalid_environment_returns_config_error_with_context() {
    let Err(error) = AppConfig::from_values(
        "RoomSense",
        "staging",
        "127.0.0.1",
        "5000",
        "info",
        "pretty",
    ) else {
        panic!("unknown environment should fail");
    };

    assert!(matches!(error, ConfigError::Environment(_)));
    assert!(error.to_string().contains("environment configuration"));
}

#[test]
fn app_name_must_not_be_empty_or_whitespace() {
    for app_name in ["", " ", "\t\n"] {
        let Err(error) =
            AppConfig::from_values(app_name, "test", "127.0.0.1", "5000", "info", "pretty")
        else {
            panic!("empty app name should fail");
        };

        assert!(matches!(error, ConfigError::EmptyAppName));
        assert_eq!(error.to_string(), "ROOMSENSE_APP_NAME must not be empty");
    }
}

#[test]
fn invalid_server_config_is_wrapped_with_context() {
    let Err(error) =
        AppConfig::from_values("RoomSense", "test", "not-an-ip", "5000", "info", "pretty")
    else {
        panic!("invalid server host should fail");
    };

    assert!(matches!(
        &error,
        ConfigError::Server(ServerConfigError::InvalidHost(_))
    ));
    assert!(error.to_string().contains("server configuration"));
}

#[test]
fn server_config_parses_host_and_port() {
    let server = ServerConfig::parse("127.0.0.1", "5000").expect("valid server config");

    assert_eq!(server.host().to_string(), "127.0.0.1");
    assert_eq!(server.port(), 5000);
}

#[test]
fn invalid_server_host_is_reported() {
    let Err(error) = ServerConfig::parse("not-an-ip", "5000") else {
        panic!("invalid host should fail");
    };

    assert!(matches!(error, ServerConfigError::InvalidHost(_)));
    assert!(error.to_string().starts_with("invalid server host:"));
}

#[test]
fn invalid_server_port_is_reported() {
    let Err(error) = ServerConfig::parse("127.0.0.1", "not-a-port") else {
        panic!("invalid port should fail");
    };

    assert!(matches!(error, ServerConfigError::InvalidPort(_)));
    assert!(error.to_string().starts_with("invalid server port:"));
}

#[test]
fn zero_server_port_is_rejected() {
    let Err(error) = ServerConfig::parse("127.0.0.1", "0") else {
        panic!("zero port should fail");
    };

    assert!(matches!(error, ServerConfigError::ZeroPort));
    assert_eq!(
        error.to_string(),
        "invalid server port: must be greater than zero"
    );
}

#[test]
fn invalid_logging_filter_and_format_are_reported() {
    let Err(filter_error) = AppConfig::from_values(
        "RoomSense",
        "test",
        "127.0.0.1",
        "5000",
        "verbose",
        "pretty",
    ) else {
        panic!("invalid logging filter should fail");
    };
    assert!(matches!(
        filter_error,
        ConfigError::Logging(LoggingConfigError::Filter(_))
    ));

    let Err(format_error) =
        AppConfig::from_values("RoomSense", "test", "127.0.0.1", "5000", "info", "xml")
    else {
        panic!("invalid logging format should fail");
    };
    assert!(matches!(
        format_error,
        ConfigError::Logging(LoggingConfigError::Format(_))
    ));
}

#[test]
fn app_config_combines_parsed_values() {
    let config = AppConfig::from_values("RoomSense", "test", "127.0.0.1", "5000", "info", "pretty")
        .expect("valid app config");

    assert_eq!(config.app_name(), "RoomSense");
    assert_eq!(config.environment(), Environment::Test);
    assert_eq!(config.server().host().to_string(), "127.0.0.1");
    assert_eq!(config.server().port(), 5000);
}
