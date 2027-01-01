use std::{
    io::{Read, Write},
    net::{SocketAddr, TcpListener, TcpStream},
    process::{Child, Command, Stdio},
    sync::Arc,
    thread,
    time::{Duration, Instant},
};

use axum::{Router, extract::State, routing::get};
use tokio::sync::Notify;
use tokio_util::sync::CancellationToken;

#[cfg(unix)]
#[test]
fn sigint_cancels_worker_and_stops_server() {
    assert_signal_shutdown("-INT", "SIGINT");
}

#[cfg(unix)]
#[test]
fn sigterm_cancels_worker_and_stops_server() {
    assert_signal_shutdown("-TERM", "SIGTERM");
}

#[cfg(unix)]
fn assert_signal_shutdown(signal: &str, expected_signal: &str) {
    let (mut child, address) = start_server();
    let pid = child.id().to_string();
    let output = Command::new("/bin/kill")
        .args([signal, &pid])
        .output()
        .expect("send shutdown signal");
    assert!(
        output.status.success(),
        "failed to send {signal}: {}",
        String::from_utf8_lossy(&output.stderr)
    );

    let deadline = Instant::now() + Duration::from_secs(5);
    loop {
        if child.try_wait().expect("check server process").is_some() {
            break;
        }
        if Instant::now() >= deadline {
            let _ = child.kill();
            let output = child.wait_with_output().expect("collect server output");
            panic!(
                "server did not stop after {signal} at {address}; stdout: {}; stderr: {}",
                String::from_utf8_lossy(&output.stdout),
                String::from_utf8_lossy(&output.stderr)
            );
        }
        thread::sleep(Duration::from_millis(20));
    }

    let output = child.wait_with_output().expect("collect server output");
    assert!(output.status.success(), "server did not exit successfully");
    let logs = format!(
        "{}{}",
        String::from_utf8_lossy(&output.stdout),
        String::from_utf8_lossy(&output.stderr)
    );
    assert!(
        logs.contains(expected_signal),
        "shutdown signal missing from logs: {logs}"
    );
    assert!(
        logs.contains("PostgreSQL pool closed"),
        "pool closure missing from logs: {logs}"
    );
    assert!(
        logs.contains("background worker stopped"),
        "worker completion missing from logs: {logs}"
    );
}

#[cfg(unix)]
fn start_server() -> (Child, SocketAddr) {
    for _ in 0..5 {
        let probe = TcpListener::bind(("127.0.0.1", 0)).expect("reserve a local port");
        let address = probe.local_addr().expect("get reserved address");
        drop(probe);

        // An isolated, deliberately unresponsive endpoint prevents importing a real .env URL.
        let unavailable = TcpListener::bind(("127.0.0.1", 0)).unwrap();
        let db_url = format!("postgres://test@{}/test", unavailable.local_addr().unwrap());
        let mut child = Command::new(env!("CARGO_BIN_EXE_roomsense-backend"))
            .env("ROOMSENSE_APP_NAME", "RoomSense")
            .env("ROOMSENSE_DATABASE_URL", db_url)
            .env("ROOMSENSE_DATABASE_ACQUIRE_TIMEOUT_MS", "100")
            .env("ROOMSENSE_DATABASE_MIN_CONNECTIONS", "0")
            .env("ROOMSENSE_ENVIRONMENT", "test")
            .env("ROOMSENSE_SERVER_HOST", address.ip().to_string())
            .env("ROOMSENSE_SERVER_PORT", address.port().to_string())
            .env("ROOMSENSE_LOG_FILTER", "info")
            .env("ROOMSENSE_LOG_FORMAT", "json")
            .env_remove("RUST_LOG")
            .stdout(Stdio::piped())
            .stderr(Stdio::piped())
            .spawn()
            .expect("start backend server");

        let deadline = Instant::now() + Duration::from_secs(5);
        loop {
            if TcpStream::connect_timeout(&address, Duration::from_millis(50)).is_ok() {
                return (child, address);
            }
            if child.try_wait().expect("check server process").is_some() {
                let output = child.wait_with_output().expect("collect server output");
                let logs = format!(
                    "{}{}",
                    String::from_utf8_lossy(&output.stdout),
                    String::from_utf8_lossy(&output.stderr)
                );
                if logs.to_lowercase().contains("address already in use") {
                    break;
                }
                panic!("server exited before becoming ready: {logs}");
            }
            if Instant::now() >= deadline {
                let _ = child.kill();
                let output = child.wait_with_output().expect("collect server output");
                panic!(
                    "server did not become ready; stdout: {}; stderr: {}",
                    String::from_utf8_lossy(&output.stdout),
                    String::from_utf8_lossy(&output.stderr)
                );
            }
            thread::sleep(Duration::from_millis(20));
        }
    }

    panic!("could not start backend after repeated port collisions");
}

#[tokio::test]
async fn graceful_shutdown_finishes_in_flight_request() {
    let listener = tokio::net::TcpListener::bind(("127.0.0.1", 0))
        .await
        .expect("bind test server");
    let address = listener.local_addr().expect("get test server address");
    let request_started = Arc::new(Notify::new());
    let app = Router::new()
        .route("/slow", get(slow_response))
        .with_state(Arc::clone(&request_started));

    let token = CancellationToken::new();
    let server_token = token.clone();
    let server = tokio::spawn(async move {
        axum::serve(listener, app)
            .with_graceful_shutdown(async move {
                server_token.cancelled().await;
            })
            .await
    });

    let request = tokio::task::spawn_blocking(move || {
        let mut stream = TcpStream::connect(address)?;
        stream.set_read_timeout(Some(Duration::from_secs(2)))?;
        write!(
            stream,
            "GET /slow HTTP/1.1\r\nHost: {address}\r\nConnection: close\r\n\r\n"
        )?;
        let mut response = String::new();
        stream.read_to_string(&mut response)?;
        Ok::<_, std::io::Error>(response)
    });

    tokio::time::timeout(Duration::from_secs(2), request_started.notified())
        .await
        .expect("slow request should start before the timeout");
    token.cancel();

    let response = request
        .await
        .expect("request task should finish")
        .expect("read HTTP response");
    assert!(response.starts_with("HTTP/1.1 200 OK"), "{response}");
    assert!(response.ends_with("completed"), "{response}");
    server
        .await
        .expect("server task should finish")
        .expect("server should shut down gracefully");
}

async fn slow_response(State(request_started): State<Arc<Notify>>) -> &'static str {
    request_started.notify_one();
    tokio::time::sleep(Duration::from_millis(100)).await;
    "completed"
}

#[test]
fn invalid_production_database_config_fails_without_exposing_credentials() {
    let output = Command::new(env!("CARGO_BIN_EXE_roomsense-backend"))
        .env("ROOMSENSE_APP_NAME", "RoomSense")
        .env("ROOMSENSE_ENVIRONMENT", "production")
        .env("ROOMSENSE_SERVER_HOST", "127.0.0.1")
        .env("ROOMSENSE_SERVER_PORT", "5000")
        .env("ROOMSENSE_LOG_FILTER", "trace")
        .env("ROOMSENSE_LOG_FORMAT", "json")
        .env(
            "ROOMSENSE_DATABASE_URL",
            "postgres://user:private-verifier@localhost:invalid/test",
        )
        .output()
        .unwrap();
    assert!(!output.status.success());
    let logs = format!(
        "{}{}",
        String::from_utf8_lossy(&output.stdout),
        String::from_utf8_lossy(&output.stderr)
    );
    assert!(logs.contains("ROOMSENSE_DATABASE_URL"));
    assert!(!logs.contains("private-verifier"));
}

#[cfg(unix)]
#[test]
fn request_logging_excludes_raw_paths_queries_headers_and_rejected_fields() {
    let (child, address) = start_server();
    let mut stream = TcpStream::connect(address).unwrap();
    stream
        .set_read_timeout(Some(Duration::from_secs(3)))
        .unwrap();
    let body =
        r#"{"email":"private@example.test","password":"synthetic-body","synthetic-field":1}"#;
    write!(stream,"POST /api/v1/auth/login?reset=synthetic-query HTTP/1.1\r\nHost: {address}\r\nAuthorization: Bearer synthetic-header\r\nContent-Type: application/json\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{body}",body.len()).unwrap();
    let mut response = String::new();
    stream.read_to_string(&mut response).unwrap();
    let mut other = TcpStream::connect(address).unwrap();
    other
        .set_read_timeout(Some(Duration::from_secs(3)))
        .unwrap();
    write!(
        other,
        "GET /synthetic-path HTTP/1.1\r\nHost: {address}\r\nConnection: close\r\n\r\n"
    )
    .unwrap();
    let mut missing = String::new();
    other.read_to_string(&mut missing).unwrap();
    Command::new("/bin/kill")
        .args(["-TERM", &child.id().to_string()])
        .status()
        .unwrap();
    let output = child.wait_with_output().unwrap();
    let logs = format!(
        "{}{}",
        String::from_utf8_lossy(&output.stdout),
        String::from_utf8_lossy(&output.stderr)
    );
    assert!(response.starts_with("HTTP/1.1 422"));
    assert!(missing.starts_with("HTTP/1.1 404"));
    assert!(logs.contains("request completed"));
    assert!(!logs.contains("synthetic-") && !logs.contains("private@example.test"));
}
